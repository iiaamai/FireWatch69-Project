import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export function paginationMetaFromTotal(total, page, limit = TABLE_PAGE_SIZE) {
  const safeTotal = Math.max(0, total);
  const totalPages = Math.max(1, Math.ceil(safeTotal / limit) || 1);
  const safePage = Math.min(Math.max(1, page), totalPages);
  return {
    page: safePage,
    limit,
    total: safeTotal,
    totalPages,
  };
}

export function slicePage(items, page, limit = TABLE_PAGE_SIZE) {
  const meta = paginationMetaFromTotal(items.length, page, limit);
  const start = (meta.page - 1) * limit;
  return {
    rows: items.slice(start, start + limit),
    meta,
  };
}
