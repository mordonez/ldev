import {CliError} from '../../../core/errors.js';
import type {
  WhereUsedMatch,
  WhereUsedMatchKind,
  WhereUsedPageMatch,
  WhereUsedQuery,
} from '../../../core/contracts/inventory.schema.js';
import {extractPageEvidence, type PageEvidence} from './liferay-inventory-page-evidence.js';
import type {LiferayInventoryPageResult} from './liferay-inventory-page.js';
import type {LiferayInventoryPagesNode} from './liferay-inventory-pages.js';
import {buildPortalAbsoluteUrl} from './liferay-inventory-url.js';

export type {
  WhereUsedMatch,
  WhereUsedMatchKind,
  WhereUsedPageMatch,
  WhereUsedQuery,
} from '../../../core/contracts/inventory.schema.js';

// ── Error helpers ──────────────────────────────────────────────────────────────

export type WhereUsedCandidateLike = {
  fullUrl: string;
  origin?: 'layout' | 'headlessStructuredContent' | 'jsonwsJournal';
};

export function extractErrorMessage(error: unknown): string {
  if (error instanceof CliError) return error.message;
  if (error instanceof Error) return error.message;
  return String(error);
}

export function isSkippableWhereUsedCandidateError(candidate: WhereUsedCandidateLike, error: unknown): boolean {
  if (candidate.origin !== 'jsonwsJournal') return false;
  const message = extractErrorMessage(error);
  return message.includes('No structured content found with friendlyUrlPath=');
}

// ── Match helpers ──────────────────────────────────────────────────────────────

export function matchEvidenceAgainstResource(evidence: PageEvidence[], query: WhereUsedQuery): WhereUsedMatch[] {
  const keys = new Set(query.keys.map((key) => normalizeWhereUsedKey(key, query.type)));
  const seen = new Set<string>();
  const matchedEvidence = normalizeWhereUsedEvidence(
    evidence
      .filter((item) => isEvidenceForResourceType(item, query.type))
      .filter((item) => item.kind !== 'journalArticle')
      .filter((item) => keys.has(normalizeWhereUsedKey(item.key, query.type))),
    query.type,
  );

  return matchedEvidence.flatMap((item) => {
    const match: WhereUsedMatch = {
      resourceType: query.type,
      matchedKey: item.key,
      matchKind: item.kind as WhereUsedMatchKind,
      label: labelForMatchKind(item.kind as WhereUsedMatchKind, item.source),
      detail: item.detail,
      source: item.source,
    };
    const identity = `${match.resourceType}\u0000${match.matchedKey}\u0000${match.matchKind}\u0000${match.detail}\u0000${match.source}`;
    if (seen.has(identity)) return [];
    seen.add(identity);
    return [match];
  });
}

export function matchPageAgainstResource(page: LiferayInventoryPageResult, query: WhereUsedQuery): WhereUsedMatch[] {
  return matchEvidenceAgainstResource(extractPageEvidence(page), query);
}

function normalizeWhereUsedKey(key: string, type: WhereUsedQuery['type']): string {
  return type === 'fragment' ? key.toLowerCase() : key;
}

function isEvidenceForResourceType(evidence: PageEvidence, type: WhereUsedQuery['type']): boolean {
  if (type === 'widget' || type === 'portlet') {
    return evidence.resourceType === 'widget' || evidence.resourceType === 'portlet';
  }
  return evidence.resourceType === type;
}

function labelForMatchKind(kind: WhereUsedMatchKind, source: PageEvidence['source']): string {
  switch (kind) {
    case 'fragmentEntry':
      return 'Fragment on page';
    case 'widgetEntry':
      return 'Widget on page';
    case 'widgetAdt':
      return 'Widget ADT';
    case 'portlet':
      return 'Portlet on layout';
    case 'journalArticleStructure':
      return source === 'renderedHtmlJournalContent'
        ? 'Journal article structure (static Journal Content rendered in HTML)'
        : 'Journal article structure';
    case 'journalArticleTemplate':
      return source === 'renderedHtmlJournalContent'
        ? 'Journal article template (static Journal Content rendered in HTML)'
        : 'Journal article template';
    case 'fragmentMappedStructure':
      return 'Fragment mapped structure';
    case 'fragmentMappedTemplate':
      return 'Fragment mapped template';
    case 'contentStructure':
      return 'Content structure';
    case 'displayPageArticle':
      return 'Display page article';
  }
}

// ── Normalize structure evidence (private) ─────────────────────────────────────

function normalizeWhereUsedEvidence(evidence: PageEvidence[], queryType: WhereUsedQuery['type']): PageEvidence[] {
  if (queryType !== 'structure') return evidence;
  return evidence.filter((item) => !isRedundantStructureEvidence(item, evidence));
}

function isRedundantStructureEvidence(evidence: PageEvidence, matchedEvidence: PageEvidence[]): boolean {
  if (evidence.kind !== 'contentStructure') return false;
  const evidenceStructureId = evidence.context?.contentStructureId ?? parseNumericKey(evidence.key);
  return matchedEvidence.some(
    (candidate) =>
      candidate.kind === 'journalArticleStructure' &&
      (candidate.key === evidence.key ||
        (evidenceStructureId !== undefined && candidate.context?.contentStructureId === evidenceStructureId)),
  );
}

function parseNumericKey(key: string): number | undefined {
  const value = Number(key);
  return Number.isFinite(value) ? value : undefined;
}

// ── Page flattening and match building ─────────────────────────────────────────

export type FlatPage = {
  fullUrl: string;
  friendlyUrl: string;
  name: string;
  layoutId: number;
  plid: number;
  hidden: boolean;
  privateLayout: boolean;
};

export function flattenPages(pages: LiferayInventoryPagesNode[], privateLayout: boolean): FlatPage[] {
  const result: FlatPage[] = [];
  const visit = (node: LiferayInventoryPagesNode): void => {
    result.push({
      fullUrl: node.fullUrl,
      friendlyUrl: node.friendlyUrl,
      name: node.name,
      layoutId: node.layoutId,
      plid: node.plid,
      hidden: node.hidden,
      privateLayout,
    });
    for (const child of node.children) visit(child);
  };
  for (const node of pages) visit(node);
  return result;
}

export function buildPageMatch(
  page: LiferayInventoryPageResult,
  entry: FlatPage,
  matches: WhereUsedMatch[],
  portalBaseUrl?: string,
): WhereUsedPageMatch {
  if (page.pageType === 'displayPage') {
    const hasRenderableView = hasDisplayPageRendering(page);
    return {
      pageType: 'displayPage',
      pageName: page.article.title,
      friendlyUrl: page.friendlyUrl,
      fullUrl: page.url,
      ...(hasRenderableView ? {viewUrl: buildPortalAbsoluteUrl(portalBaseUrl, page.url)} : {}),
      privateLayout: entry.privateLayout,
      ...(page.adminUrls ? {editUrl: page.adminUrls.edit} : {}),
      matches,
    };
  }

  if (page.pageType === 'regularPage') {
    return {
      pageType: 'regularPage',
      pageName: page.pageName,
      friendlyUrl: page.friendlyUrl,
      fullUrl: page.url,
      viewUrl: buildPortalAbsoluteUrl(portalBaseUrl, page.url),
      layoutId: page.layout.layoutId,
      plid: page.layout.plid,
      hidden: page.layout.hidden,
      privateLayout: page.privateLayout,
      editUrl: page.adminUrls.edit,
      matches,
    };
  }

  return {
    pageType: 'regularPage',
    pageName: entry.name,
    friendlyUrl: entry.friendlyUrl,
    fullUrl: entry.fullUrl,
    viewUrl: buildPortalAbsoluteUrl(portalBaseUrl, entry.fullUrl),
    layoutId: entry.layoutId,
    plid: entry.plid,
    hidden: entry.hidden,
    privateLayout: entry.privateLayout,
    matches,
  };
}

function hasDisplayPageRendering(page: Extract<LiferayInventoryPageResult, {pageType: 'displayPage'}>): boolean {
  return (
    page.journalArticles?.some((article) => {
      const renderedDisplayTemplate = article.renderedContents?.some(
        (candidate) =>
          candidate.markedAsDefault === true &&
          typeof candidate.contentTemplateName === 'string' &&
          typeof candidate.renderedContentURL === 'string' &&
          candidate.renderedContentURL.includes('/rendered-content-by-display-page/'),
      );

      return Boolean(
        article.displayPageDefaultTemplate ||
        article.displayPageTemplateCandidates?.length ||
        article.displayPageDdmTemplates?.length ||
        renderedDisplayTemplate,
      );
    }) ?? false
  );
}
