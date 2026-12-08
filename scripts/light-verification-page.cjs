// Identify challenge pages through explicit markers; analytics branding is ordinary page content.
module.exports = function verificationPage(name, text) {
  if (name !== 'core/http/VerificationSupport.ts') return text;
  return text.replace("sample.includes('Cloudflare') || ", '');
};
