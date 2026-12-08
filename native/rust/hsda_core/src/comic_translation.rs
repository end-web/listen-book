use crate::{borrowed, Buffer};
use json::JsonValue;
use std::collections::BTreeMap;
use std::ffi::c_void;
use std::path::Path;
use unicode_normalization::UnicodeNormalization;

#[derive(Default)]
struct TrieNode {
    children: BTreeMap<u16, usize>,
    token: Option<usize>,
}

#[repr(C)]
pub struct ComicConfig {
    pub heads: u32,
    pub head_size: u32,
    pub pad: i64,
}

pub struct ComicModel {
    vocab: Vec<String>,
    scores: Vec<f64>,
    trie: Vec<TrieNode>,
    special: Vec<(String, i64)>,
    unknown: i64,
    unknown_score: f64,
    start: i64,
    eos: i64,
    blocked: Vec<i64>,
    config: ComicConfig,
}

fn read_json(path: &Path) -> Result<JsonValue, u32> {
    json::parse(&std::fs::read_to_string(path).map_err(|_| 1u32)?).map_err(|_| 1)
}

fn space(c: char) -> bool {
    matches!(c, '\t'..='\r' | ' ' | '\u{00a0}' | '\u{1680}' | '\u{2000}'..='\u{200a}' |
        '\u{2028}' | '\u{2029}' | '\u{202f}' | '\u{205f}' | '\u{3000}' | '\u{feff}')
}

fn trim(text: &str) -> &str { text.trim_matches(space) }

fn normalize(text: &str) -> String {
    let filtered: String = text.chars().filter_map(|c| match c {
        '\u{0001}'..='\u{0008}' | '\u{000b}' | '\u{000e}'..='\u{001f}' |
            '\u{007f}' | '\u{008f}' | '\u{009f}' => None,
        '\t' | '\n' | '\u{000c}' | '\r' | '\u{1680}' | '\u{200b}' | '\u{200c}' |
            '\u{200e}' | '\u{200f}' | '\u{2028}' | '\u{2029}' | '▁' |
            '\u{feff}' | '\u{fffd}' => Some(' '),
        _ => Some(c),
    }).collect();
    filtered.split('～').map(|part| part.nfkc().collect::<String>()).collect::<Vec<_>>().join("～")
}

impl ComicModel {
    fn load(directory: &Path) -> Result<Self, u32> {
        let tokenizer = read_json(&directory.join("tokenizer.json"))?;
        let config = read_json(&directory.join("config.json"))?;
        let generation = read_json(&directory.join("generation_config.json"))?;
        let mut model = Self {
            vocab: Vec::new(), scores: Vec::new(), trie: vec![TrieNode::default()],
            special: Vec::new(), unknown: tokenizer["model"]["unk_id"].as_i64().ok_or(1u32)?,
            unknown_score: 0.0,
            start: generation["decoder_start_token_id"].as_i64().ok_or(1u32)?,
            eos: generation["eos_token_id"].as_i64().ok_or(1u32)?,
            blocked: generation["bad_words_ids"].members().filter_map(|v| v[0].as_i64()).collect(),
            config: ComicConfig {
                heads: config["decoder_attention_heads"].as_u32().ok_or(1u32)?,
                head_size: config["d_model"].as_u32().ok_or(1u32)? /
                    config["decoder_attention_heads"].as_u32().ok_or(1u32)?,
                pad: config["pad_token_id"].as_i64().ok_or(1u32)?,
            },
        };
        for piece in tokenizer["model"]["vocab"].members() {
            let token = piece[0].as_str().ok_or(1u32)?.to_owned();
            let id = model.vocab.len();
            let mut node = 0;
            for unit in token.encode_utf16() {
                node = match model.trie[node].children.get(&unit).copied() {
                    Some(next) => next,
                    None => {
                        let next = model.trie.len();
                        model.trie.push(TrieNode::default());
                        model.trie[node].children.insert(unit, next);
                        next
                    }
                };
            }
            model.trie[node].token = Some(id);
            model.vocab.push(token);
            model.scores.push(piece[1].as_f64().ok_or(1u32)?);
        }
        model.unknown_score = model.scores.iter().copied().fold(f64::INFINITY, f64::min) - 10.0;
        model.scores[model.unknown as usize] = model.unknown_score;
        for token in tokenizer["added_tokens"].members() {
            model.special.push((token["content"].as_str().ok_or(1u32)?.to_owned(),
                token["id"].as_i64().ok_or(1u32)?));
        }
        Ok(model)
    }

    // UTF-16 lattice positions and first-wins ties match the bundled Transformers.js tokenizer.
    fn encode_word(&self, word: &str, output: &mut Vec<i64>) {
        let units: Vec<u16> = format!("▁{word}").encode_utf16().collect();
        let mut score = vec![f64::NEG_INFINITY; units.len() + 1];
        let mut previous = vec![(0, self.unknown); units.len() + 1];
        score[0] = 0.0;
        for start in 0..units.len() {
            let mut node = 0;
            let mut single = false;
            for end in start..units.len() {
                let Some(next) = self.trie[node].children.get(&units[end]).copied() else { break; };
                node = next;
                if let Some(id) = self.trie[node].token {
                    single |= end == start;
                    let candidate = score[start] + self.scores[id];
                    if candidate > score[end + 1] {
                        score[end + 1] = candidate;
                        previous[end + 1] = (start, id as i64);
                    }
                }
            }
            if !single && score[start] + self.unknown_score > score[start + 1] {
                score[start + 1] = score[start] + self.unknown_score;
                previous[start + 1] = (start, self.unknown);
            }
        }
        let mut tokens = Vec::new();
        let mut end = units.len();
        while end > 0 {
            let (start, id) = previous[end];
            tokens.push(id);
            end = start;
        }
        for id in tokens.into_iter().rev() {
            if id != self.unknown || output.last() != Some(&id) { output.push(id); }
        }
    }

    fn encode_section(&self, text: &str, output: &mut Vec<i64>) {
        let normalized = normalize(text);
        let mut section = Vec::new();
        for word in normalized.split(space).filter(|s| !s.is_empty()) {
            self.encode_word(word, &mut section);
        }
        output.extend(section);
    }

    fn encode(&self, text: &str) -> Vec<i64> {
        let mut output = Vec::new();
        let mut remaining = trim(text);
        if let Some(rest) = remaining.strip_prefix(">>") {
            if let Some(end) = rest.find("<<") {
                if end > 0 && rest[..end].chars().all(|c| c.is_ascii_alphanumeric() || c == '_') {
                    let language = &remaining[..end + 4];
                    output.push(self.vocab.iter().position(|s| s == language).map_or(self.unknown, |i| i as i64));
                    remaining = remaining[end + 4..].trim_start_matches(space);
                }
            }
        }
        while !remaining.is_empty() {
            let next = self.special.iter().filter_map(|(token, id)| remaining.find(token)
                .map(|at| (at, token.len(), *id))).min_by_key(|v| v.0);
            if let Some((at, length, id)) = next {
                self.encode_section(&remaining[..at], &mut output);
                output.push(id);
                remaining = &remaining[at + length..];
            } else {
                self.encode_section(remaining, &mut output);
                break;
            }
        }
        output.push(self.eos);
        output
    }

    fn decode(&self, ids: &[i64]) -> String {
        let mut text = String::new();
        for &id in ids {
            if self.special.iter().any(|(_, special)| *special == id) { continue; }
            let token = self.vocab[id as usize].replace('▁', " ");
            if text.is_empty() { text.push_str(token.strip_prefix(' ').unwrap_or(&token)); }
            else { text.push_str(&token); }
        }
        for (from, to) in [(" .", "."), (" ?", "?"), (" !", "!"), (" ,", ","), (" ' ", "'"),
            (" n't", "n't"), (" 'm", "'m"), (" 's", "'s"), (" 've", "'ve"), (" 're", "'re")] {
            text = text.replace(from, to);
        }
        trim(&text).to_owned()
    }
}

pub type DecoderStep = unsafe extern "C" fn(*mut c_void, *const i64, usize, i64, usize,
    *mut *const f32, *mut usize) -> bool;

fn source_character(c: char, language: u32) -> bool {
    match language {
        0 => matches!(c, '\u{3400}'..='\u{9fff}'),
        2 => matches!(c, '\u{3040}'..='\u{30ff}' | '\u{3400}'..='\u{9fff}'),
        3 => matches!(c, '\u{1100}'..='\u{11ff}' | '\u{3130}'..='\u{318f}' | '\u{ac00}'..='\u{d7af}'),
        _ => c.is_ascii_alphabetic(),
    }
}

fn parts(text: &str) -> Vec<&str> {
    let mut result = Vec::new();
    let mut start = 0;
    let mut count = 0;
    for (at, c) in text.char_indices() {
        if matches!(c, '。' | '！' | '？' | '!' | '?' | '\n') {
            result.push(&text[start..at + c.len_utf8()]);
            start = at + c.len_utf8();
            count = 0;
        } else {
            if count == 100 { result.push(&text[start..at]); start = at; count = 0; }
            count += 1;
        }
    }
    if start < text.len() { result.push(&text[start..]); }
    result
}

unsafe fn translate(model: &ComicModel, text: &str, language: u32, step: DecoderStep,
    context: *mut c_void) -> Result<String, u32> {
    let mut output = Vec::new();
    for part in parts(text) {
        if !part.chars().any(|c| source_character(c, language)) {
            output.push(trim(part).to_owned());
            continue;
        }
        let input = model.encode(part);
        let mut tokens = Vec::new();
        let mut last = model.start;
        for index in 0..256 {
            let mut logits = std::ptr::null();
            let mut length = 0;
            if !step(context, input.as_ptr(), input.len(), last, index, &mut logits, &mut length) {
                return Err(1);
            }
            let scores = borrowed(logits, length);
            let mut best_score = f32::NEG_INFINITY;
            let mut best = 0;
            for (id, &score) in scores.iter().enumerate() {
                if !model.blocked.contains(&(id as i64)) && score > best_score {
                    best = id as i64;
                    best_score = score;
                }
            }
            if best == model.eos { break; }
            tokens.push(best);
            last = best;
        }
        let text = model.decode(&tokens);
        if text.is_empty() || text.encode_utf16().count() > 2000 { return Err(2); }
        output.push(text);
    }
    let text = output.join(" ");
    let text = trim(&text);
    if text.is_empty() || text.encode_utf16().count() > 2000 { return Err(2); }
    Ok(text.to_owned())
}

#[no_mangle]
pub unsafe extern "C" fn hsda_comic_model_create(path: *const u8, length: usize) -> *mut ComicModel {
    let directory = String::from_utf8_lossy(borrowed(path, length));
    match ComicModel::load(Path::new(directory.as_ref())) {
        Ok(model) => Box::into_raw(Box::new(model)),
        Err(_) => std::ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn hsda_comic_model_config(model: *const ComicModel) -> ComicConfig {
    ComicConfig { heads: (*model).config.heads, head_size: (*model).config.head_size, pad: (*model).config.pad }
}

#[no_mangle]
pub unsafe extern "C" fn hsda_comic_model_free(model: *mut ComicModel) {
    if !model.is_null() { drop(Box::from_raw(model)); }
}

#[no_mangle]
pub unsafe extern "C" fn hsda_comic_translate(model: *const ComicModel, input: *const u8,
    length: usize, language: u32, step: DecoderStep, context: *mut c_void) -> Buffer<u8> {
    let text = String::from_utf8_lossy(borrowed(input, length));
    match translate(&*model, &text, language, step, context) {
        Ok(text) => Buffer::from_vec(text.into_bytes()),
        Err(status) => Buffer::error(status),
    }
}
