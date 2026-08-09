# Glow for Facebook
A simple, clean, and powerful tweak for Facebook

## Facebook 536 — Glow + ReelsBlocker RC2

This branch starts from the confirmed-working Glow-only build and adds a narrowly scoped Reels blocker for **Facebook 536.0.0 (810658357), arm64, iOS 15.1+**.

Unlike the previous crashing experiment, `ReelsBlocker` does not patch a function during launch and does not link to Substrate. It waits one second, verifies the exact Facebook version/build and then installs four encoding-checked Objective-C method replacements.

It removes Facebook's combined Video/Reels shortcut by exact bookmark ID, removes profile Reels tabs by exact `itemId`, and rejects exact Shorts/Reels intent classes and URLs. Changes to tab arrays are deferred until Facebook finishes its own setter call, then the selected index is moved before an item is removed. Ordinary Watch/VOD posts and routes remain available even though the combined shortcut is hidden.

Glow preferences for its Reels carousel, recommendations, PYMK, Story PYMK and ads filters are enabled automatically. The workflow only accepts the exact analyzed IPA and creates a pseudo-signed TrollStore/AppSync build.

Run **Actions → Build Facebook Glow + Safe Reels Blocker → Run workflow**. The result appears in a draft release as `Facebook_536.0.0_Glow_ReelsBlocker_RC2.ipa`.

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
  <li>Navigate to the <strong>Actions tab</strong> in your forked repository and select <strong>Build Facebook Glow + Safe Reels Blocker</strong>.</li>
  <li>Click the <strong>Run workflow</strong> button located on the right side.</li>
  <li>Use the prefilled direct URL to the analyzed decrypted Facebook 536.0.0 IPA.</li>
  <li><strong>NOTE:</strong> Make sure to provide a direct download link to the file, not a link to a webpage. Otherwise, the process will fail.</li>
  <li>You can change the display name. The bundle ID stays <code>com.facebook.Facebook</code> to preserve Facebook login, keychain, and entitlements.</li>
  <li>Make sure all inputs are correct, then click <strong>Run workflow</strong> to start the process.</li>
  <li>Wait for the build to finish. You can download <strong>Glow for Facebook</strong> app from the releases section of your forked repo. (If you can't find the releases section, go to your forked repo and add /releases to the URL, i.e., github.com/user/Glow/releases.)</li>
</ol>
