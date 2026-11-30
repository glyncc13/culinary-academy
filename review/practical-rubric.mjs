export const ratings = [
  '0 — Evidence absent',
  '1 — Needs coaching',
  '2 — Competent',
  '3 — Consistent and independent',
];

export function practicalOutcome(safety, scores, gateLabel = 'safety check') {
  if (safety === 'stop') return 'Stop and reassess after remediation.';
  if (safety !== 'met' || scores.length !== 3 || scores.some(score => !Number.isInteger(score) || score < 0 || score > 3)) {
    return 'Record the ' + gateLabel + ' and every observation to see an outcome.';
  }
  return scores.every(score => score >= 2)
    ? 'Draft outcome: competent on this observation.'
    : 'More evidence or another supervised attempt is needed.';
}
