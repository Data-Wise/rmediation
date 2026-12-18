# RMediation artwork

The Yazd series mark for RMediation, from the Inside variant (Latin name plus the Persian motif name), is
`RMediation.svg`. Both marks are centered on a transparent square (viewBox `-30 0 460 460`) to reserve the same space before and
after the image loads. The favicon is the original series mark without the Persian lettering, which is too small to read at
icon sizes. Keep manifest paths relative so both the release site and its dev subdirectory can load the icons.

From the repository root, use librsvg and ImageMagick to export the assets.

```sh
rsvg-convert pkgdown/brand/RMediation.svg > man/figures/logo.png
(
  cd pkgdown/favicon || exit 1
  rsvg-convert -w 96 favicon.svg > favicon-96x96.png
  rsvg-convert -w 180 favicon.svg > apple-touch-icon.png
  rsvg-convert -w 192 favicon.svg > web-app-manifest-192x192.png
  rsvg-convert -w 512 favicon.svg > web-app-manifest-512x512.png
  magick web-app-manifest-512x512.png -define icon:auto-resize=64,48,32,16 favicon.ico
)
```
