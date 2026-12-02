import { error } from '@sveltejs/kit';
import { isLegalSlug, legalDocuments } from '#lib/legal/documents.js';
import type { EntryGenerator, PageLoad } from './$types';

export const entries: EntryGenerator = () => Object.keys(legalDocuments).map((doc) => ({ doc }));

export const load: PageLoad = ({ params }) => {
  if (!isLegalSlug(params.doc)) error(404);

  return legalDocuments[params.doc];
};
