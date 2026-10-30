export const RECORD_STATUS = Object.freeze({
  ACTIVE: 'active',
  ARCHIVED: 'archived',
});

export const RECORD_STATUS_VALUES = Object.freeze(Object.values(RECORD_STATUS));

/** List filter: default lists exclude archived records. */
export const LIST_VIEW = Object.freeze({
  ACTIVE: 'active',
  ARCHIVED: 'archived',
  ALL: 'all',
});

export const LIST_VIEW_VALUES = Object.freeze(Object.values(LIST_VIEW));
