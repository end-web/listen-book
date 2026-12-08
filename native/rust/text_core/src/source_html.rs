use crate::{js_space, tag_end};
use std::collections::BTreeMap;

/// Opening-tag geometry and same-tag ends, shared by all fields of one HTML input.
pub fn document(input: &[u16]) -> Vec<u32> {
    let mut output = Vec::new();
    let mut stacks: BTreeMap<Vec<u16>, (usize, Vec<usize>)> = BTreeMap::new();
    let mut generic_end = 0;
    for at in 0..input.len() {
        if input[at] != 60 { continue; }
        let closing = input.get(at + 1) == Some(&47);
        let first = at + if closing { 2 } else { 1 };
        if !input.get(first).is_some_and(|c| matches!(c, 65..=90 | 97..=122)) { continue; }
        let mut name_end = first + 1;
        while input.get(name_end).is_some_and(|c| matches!(c, 45 | 48..=57 | 65..=90 | 95 | 97..=122)) {
            name_end += 1;
        }
        let end = if input.get(name_end) == Some(&62) { Some(name_end + 1) }
            else if input.get(name_end).is_some_and(|&c| js_space(c)) { tag_end(input, name_end + 1) }
            else { None };
        let Some(end) = end else { continue; };
        let name: Vec<u16> = input[first..name_end].iter().map(|&c| if (65..=90).contains(&c) { c + 32 } else { c }).collect();
        let (last_end, stack) = stacks.entry(name).or_default();
        if at < *last_end { continue; }
        *last_end = end;
        if closing {
            if let Some(index) = stack.pop() { output[index + 3] = end as u32; }
        } else {
            let index = output.len();
            let generic = at >= generic_end;
            if generic { generic_end = end; }
            output.extend_from_slice(&[at as u32, end as u32, name_end as u32, u32::MAX, generic as u32]);
            if input[end - 2] != 47 { stack.push(index); }
        }
    }
    output
}

/// Pair the exact same-tag pattern consumed by the imported selector engine.
pub fn pairs(input: &[u16], tag: &[u16]) -> Vec<u32> {
    let mut pairs = Vec::new();
    let mut stack = Vec::new();
    let mut at = 0;
    while at < input.len() {
        if input[at] != 60 { at += 1; continue; }
        let closing = input.get(at + 1) == Some(&47);
        let first = at + if closing { 2 } else { 1 };
        let after = first + tag.len();
        let matched = input.get(first..after).is_some_and(|name| name.iter().zip(tag).all(|(&a, &b)|
            a == b || (a <= 127 && b <= 127 && (a as u8).eq_ignore_ascii_case(&(b as u8)))));
        if !matched { at += 1; continue; }
        let end = if input.get(after) == Some(&62) { Some(after + 1) }
            else if input.get(after).is_some_and(|&c| js_space(c)) { tag_end(input, after + 1) }
            else { None };
        if let Some(end) = end {
            if closing {
                if let Some(index) = stack.pop() { pairs[index + 1] = end as u32; }
            } else if input[end - 2] != 47 {
                stack.push(pairs.len());
                pairs.extend_from_slice(&[at as u32, u32::MAX]);
            }
            at = end;
        } else { at += 1; }
    }
    pairs
}
