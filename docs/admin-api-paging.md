# Admin list paging: the contract the dashboard draws against

Every admin list returns one page and the size of the whole list, so the dashboard can
print "1-50 of 1,120" and a next button without a second request for the count. The
`X-Admin-Token` header is required exactly as before.

## Request

```
GET /api/v1/admin/series?limit=50&offset=0
GET /api/v1/admin/episodes?limit=50&offset=0
GET /api/v1/admin/episodes?seriesId=<id>&limit=50&offset=0
GET /api/v1/admin/users?limit=50&offset=0
GET /api/v1/admin/users?q=dana&limit=50&offset=0
GET /api/v1/admin/transactions?limit=50&offset=0
GET /api/v1/admin/orders?limit=50&offset=0
GET /api/v1/admin/notifications?limit=50&offset=0
```

| Param | Meaning |
|---|---|
| `limit` | Rows per page. Capped per list (series 500, episodes 1000, users 1000, push log 500, transactions and orders 200). A missing, non-numeric or zero value counts as "no limit given", and the list's own default applies. |
| `offset` | Rows to skip. Negative or junk counts as 0. |

No params keeps the behaviour an existing caller already had: the first page at that
list's default size. `q` on users filters by email or name and composes with paging;
`seriesId` on episodes narrows the list and the count.

## Response

```json
{ "data": { "items": [ ... ], "total": 1120, "limit": 50, "offset": 0, "hasMore": true } }
```

| Field | Meaning |
|---|---|
| `items` | The rows on this page |
| `total` | How many rows the list holds in all (respects `seriesId`, `q`, and the transaction filters) |
| `limit` | The page size actually applied |
| `offset` | The offset actually applied |
| `hasMore` | `offset + items.length < total`, computed server-side so the page never has to guess |

## Printing "1-50 of 1,000"

```js
const pageSize = 50;
const offset = (page - 1) * pageSize;
const res = await fetch(`/api/v1/admin/series?limit=${pageSize}&offset=${offset}`, { headers });
const { items, total, limit, offset: applied, hasMore } = res.data;

label.textContent = total === 0
  ? 'No series'
  : `${applied + 1}-${applied + items.length} of ${total}`;
nextButton.disabled = !hasMore;
```

One request per page; no second call for the count.

## What changed in this pass

`GET /admin/users` and `GET /admin/notifications` (the sent-broadcast list, which reads
`push_log`) stopped at a fixed cap with no count: users at 500 rows, the push log at 200.
Both now carry the envelope above and page. `/admin/users` also loads the page's devices
in one query instead of one per row.

The lists that already paged (series, episodes, transactions, orders) keep their shapes;
`backend/test/admin-paging.test.mjs` pins the envelope on all of them so a later change
cannot quietly drop `total` or `hasMore`.
