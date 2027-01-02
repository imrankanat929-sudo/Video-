// Сохраняет черновики документов в docs/legal, чтобы их можно было отправить юристу: npm run legal
import { mkdirSync, writeFileSync } from 'node:fs';

import { LEGAL_DOCUMENTS } from '../src/legal/documents.ts';

const folder = new URL('../docs/legal/', import.meta.url);
mkdirSync(folder, { recursive: true });
for (const [id, doc] of Object.entries(LEGAL_DOCUMENTS)) {
  const body = doc.sections.map((s) => `## ${s.heading}\n\n${s.paragraphs.join('\n\n')}`).join('\n\n');
  const text = `# ${doc.title}\n\n> Черновик для проверки юристом. В силу не вступил. Места в [скобках] нужно заполнить.\n\nРедакция: ${doc.updated}\n\n${body}\n`;
  writeFileSync(new URL(`${id}.md`, folder), text);
}
