# Glow for Facebook
A simple, clean, and powerful tweak for Facebook

## Facebook 536 Following Only — Ponytail build

This branch is rebuilt from `main` and intentionally has one private hook: Facebook's main-feed name is changed to its native chronological `NewsFeedMostRecent` feed. Glow v1.3.1 handles recommendations, the Home Reels carousel, PYMK, story PYMK, and ads; those preferences are enabled automatically.

The previous experimental version had roughly 30 hooks into Facebook's private feed, tab, route, and Reels internals. They are not present here. The companion source is a single file: [`FollowingOnly/FollowingOnly.m`](FollowingOnly/FollowingOnly.m).

Target: **Facebook 536.0.0 (810658357), arm64, iOS 15.1+**. The workflow accepts only the exact analyzed decrypted IPA and creates a pseudo-signed build for TrollStore/AppSync.

After the first launch, long-press the Reels shortcut and choose **Hide**. This uses Facebook's own persistent shortcut setting instead of another fragile tab hook. Deep links or Reels opened from followed profiles are not globally intercepted; doing that safely would require restoring the crash-prone hook surface this branch removes.

Run **Actions → Build Facebook Following Only (Ponytail) → Run workflow**. The exact Facebook IPA URL is already filled in; the result appears in a draft release as `Facebook_536.0.0_FollowingOnly_Ponytail_Glow_v1.3.1.ipa`.

## Screenshots
<table>
   <tr>
      <td><img src="Sileo/screenshot1.jpg" alt="Screenshot 1" /></td>
      <td><img src="Sileo/screenshot2.jpg" alt="Screenshot 2" /></td>
      <td><img src="Sileo/screenshot3.jpg" alt="Screenshot 3" /></td>
   </tr>
</table>

<details>
  <summary>More screenshots</summary>
  <table>
    <tr>
      <td><img src="Sileo/screenshot4.jpg" alt="Screenshot 4" /></td>
      <td><img src="Sileo/screenshot5.jpg" alt="Screenshot 5" /></td>
      <td><img src="Sileo/screenshot6.jpg" alt="Screenshot 6" /></td>
    </tr>
  </table>
</details>

## Main Features
<li>Download Media: Download whatever you like — videos, images, Reels, and even stories</li>
<li>Anonymity: Stay unseen. View stories and mark them as seen only when you want to</li>
<li>Confirmation: Worried about accidental likes? Now you can relax</li>
<li>Simplicity: Flexible, intuitive settings — all tailored to you</li>
<li>And More: Glow isn’t just a list of features. It unlocks even more tools for comfort and privacy</li>
<br>


**Glow settings are available via long press on any tab**


## Reviews
Review by [@qbap](https://github.com/qbap) on ONE Jailbreak: https://onejailbreak.com/blog/glow-facebook-ipa/

## How to build a Glow for Facebook app using Github actions
> [!NOTE]
> If this your first time, complete following steps before starting:
>
> 1. Fork this repository using the fork button on the top right
> 2. On your forked repository, go to **Actions** tab and click **I understand my workflows, go ahead and enable them**.

<ol>
  <li>Click on <strong>Sync fork</strong>, and if your branch is out-of-date, click on <strong>Update branch</strong>.</li>
  <li>Navigate to the <strong>Actions tab</strong> in your forked repository and select <strong>Build Facebook Following Only (Ponytail)</strong>.</li>
  <li>Click the <strong>Run workflow</strong> button located on the right side.</li>
  <li>Use the prefilled direct URL to the analyzed decrypted Facebook 536.0.0 IPA.</li>
  <li><strong>NOTE:</strong> Make sure to provide a direct download link to the file, not a link to a webpage. Otherwise, the process will fail.</li>
  <li>You can change the display name. The bundle ID stays <code>com.facebook.Facebook</code> to preserve Facebook login, keychain, and entitlements.</li>
  <li>Make sure all inputs are correct, then click <strong>Run workflow</strong> to start the process.</li>
  <li>Wait for the build to finish. You can download <strong>Glow for Facebook</strong> app from the releases section of your forked repo. (If you can't find the releases section, go to your forked repo and add /releases to the URL, i.e., github.com/user/Glow/releases.)</li>
</ol>
