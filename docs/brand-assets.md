# Login brand marks

Bundled assets for the sign-in buttons. Everything ships inside the APK; the app
never fetches a logo over the network.

Files live in `short-drama-mobile/assets/images/brand/` and are used by
`lib/presentation/auth/login_screen.dart`.

| File | Brand | Official source | What we did to it |
| --- | --- | --- | --- |
| `brand_google_g.png` | Google "G" | https://developers.google.com/static/identity/images/g-logo.png (from the Sign in with Google branding guidelines, https://developers.google.com/identity/branding-guidelines) | Trimmed the transparent margin, kept the official colours and proportions. |
| `brand_apple_black.png`, `brand_apple_white.png` | Apple | The Apple mark Apple ships with its Sign in with Apple SDK: https://appleid.cdn-apple.com/appleauth/static/jsapi/appleid/1/en_US/appleid.auth.js (vector path), governed by https://developer.apple.com/design/human-interface-guidelines/sign-in-with-apple | Rendered the official path, trimmed; the white variant is the same shape for the black button. |
| `brand_wechat.png` | WeChat | https://assets.newsroom.wechat.com/wechat/resources/WeChatLogo.png and the official pack `WeChat 标志.zip` (`png/全彩标志.png`) from the WeChat Newsroom branding guidelines, https://newsroom.wechat.com/newsRooms/BrandingGuidelines | Cropped the emblem out of the official logo lockup; kept WeChat green as the tile background. |
| `brand_qq.png` | QQ (Tencent) | https://qzonestyle.gtimg.cn/qzone/qzact/act/external/qdesign/Brand/BrandDesign/SignLogo/SignLogo_1_1.png from the QQ Design brand page, https://qq.design/brand/BrandDesign/Logo/ | Cropped the penguin symbol out of the official horizontal sign-logo lockup, removed the white background. |
| `brand_weibo.png` | Weibo | http://www.sinaimg.cn/blog/developer/wiki/LOGO_64x64.png from the official mark download page, https://open.weibo.com/wiki/微博标识下载 | Unmodified (64x64 is the largest square the official page publishes). |
| `brand_douyin.png` | Douyin | Publisher's own app icon from the App Store listing (iTunes lookup for bundle id `com.ss.iphone.ugc.Aweme`, artwork hosted by Apple at `is1-ssl.mzstatic.com`) | Downscaled to 128px. See the note below. |

## How the buttons use them

- **Google**: white button, `#DADCE0` border, 4dp radius, 18dp G mark, label
  "Continue with Google" in medium weight `#3C4043` - the light-theme style from
  Google's branding guidelines. The mark keeps its own clear space and is never
  recoloured or stretched.
- **Apple**: black button, white Apple mark, label "Continue with Apple" - the
  black style from Apple's Sign in with Apple guidelines.
- **WeChat / QQ / Weibo / Douyin**: 52dp rounded tiles. WeChat and Douyin use
  their own brand-coloured tiles; QQ and Weibo sit on a white tile with a light
  border. No logo is recoloured, rotated, outlined or given effects, and none is
  used as decoration outside the sign-in button.

## Douyin caveat

Douyin's developer and brand pages do not publish a downloadable logo asset
(the brand-specification pages are script-rendered documents with no asset
links). Rather than draw a lookalike, the app uses the icon ByteDance itself
publishes for the Douyin app on the App Store. If the owner wants a mark taken
straight from Douyin's brand guidelines, that file has to be obtained from
ByteDance (their brand request form) and dropped in at the same path.

## Terms of use (summary, not legal advice)

Each mark stays the property of its owner and is used only to identify the
provider on its own sign-in button, which is what all five brands' guidelines
allow. None of these files may be used in marketing, as an app icon, or as a
generic decorative element. Keep each brand's colours and proportions as
shipped, keep the clear space around the mark, and do not imply partnership or
endorsement beyond "you can sign in with this provider".
