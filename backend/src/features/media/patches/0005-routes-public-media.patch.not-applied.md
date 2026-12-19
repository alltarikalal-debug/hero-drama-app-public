# 0005-routes-public-media.patch is not needed: the tree already does this

The patch added one alternative to the `PUBLIC` expression in
`backend/src/routes.js`:

    || (req.method === 'GET' && /^\/media\/file\/.+$/.test(p))

That alternative is in the tree already - `backend/src/routes.js`, in the
`PUBLIC` expression inside `handle()`, with the same WS2 comment above it: the
media file route serves posters, thumbnails, logos and CMS images to a client
that has no token yet, and video is refused inside the route itself.

So the patch cannot apply any more, and it should not: it would be a second
copy of a line that is already there. The structure gate (R18) asks for either
a re-cut patch or this file, and this is the honest one - the change landed
through the release import rather than through the patch stream.

The other patches in this folder (`0001`, `0002`, `0003`) are unaffected.
