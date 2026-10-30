export const DEFAULT_PAGE = 1;
export const DEFAULT_LIMIT = 25;
export const MAX_LIMIT = 100;

export function parsePagination(query = {}) {
  const pageRaw = Number.parseInt(String(query.page ?? ''), 10);
  const limitRaw = Number.parseInt(String(query.limit ?? ''), 10);
  const page = Number.isFinite(pageRaw) && pageRaw > 0 ? pageRaw : DEFAULT_PAGE;
  let limit = Number.isFinite(limitRaw) && limitRaw > 0 ? limitRaw : DEFAULT_LIMIT;
  limit = Math.min(MAX_LIMIT, limit);
  const skip = (page - 1) * limit;
  return { page, limit, skip };
}

export function paginationMeta(page, limit, total) {
  const safeTotal = Math.max(0, total);
  const totalPages = safeTotal === 0 ? 0 : Math.ceil(safeTotal / limit);
  return {
    page,
    limit,
    total: safeTotal,
    totalPages,
  };
}
