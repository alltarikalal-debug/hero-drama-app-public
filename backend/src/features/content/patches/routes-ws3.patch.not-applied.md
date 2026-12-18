# Not applied as a patch: its change is already in the tree

`routes-ws3.patch` was applied by the gatekeeper when WS3 merged (PR #13, merge
commit ff20f179). It is kept as the record of what that stream asked for, not as
a pending change.

It can no longer be applied or reversed as a patch because `backend/src/routes.js`
has moved several times since, so the context no longer matches. The change it
carried is in the tree: the content routes are registered and the content
contract passes against them.

If someone needs to change those routes again, edit `routes.js` directly. Do not
re-cut this file to fit: the patch's job was done at the merge.
