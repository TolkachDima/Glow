# Glow for Facebook
A simple, clean, and powerful tweak for Facebook

## Following-only build for Facebook 536.0.0

This branch adds the open-source [`FollowingOnly`](FollowingOnly/) companion to Glow. It targets **Facebook 536.0.0 (810658357), arm64, iOS 15.1+** and makes Home use Facebook's native chronological `NewsFeedMostRecent` / `MOST_RECENT_FEED_DEFAULT` Feeds surface instead of the recommendation-heavy ranked feed.

The companion also applies defense-in-depth filters that:

- remove Reels/Shorts feed units and carousels;
- remove suggested, recommended, unconnected, PYMK, sponsored, and ad units;
- remove main and profile/page Reels tabs at the app-section and rendered sub-navigation layers;
- reject Facebook 536's Shorts feed validators;
- block Reels/Shorts intent targets and `fb://shorts` routes;
- disable Reels-tab background auto-refresh triggers.

The workflow intentionally rejects every Facebook version/build except `536.0.0 (810658357)` and verifies the analyzed main/FBSharedFramework binary hashes. Facebook's private model names change frequently, so using this dylib on another build is unsafe. The runtime guard also disables all hooks if the app version does not match.

> [!IMPORTANT]
> Static checks and IPA injection are automated. Final behavior still needs an on-device smoke test because Facebook can change server-delivered feed models without changing the app binary.

### Build

1. Open **Actions → Build Facebook Following Only → Run workflow** on this branch.
2. Supply a direct URL to a decrypted Facebook `536.0.0 (810658357)` IPA.
3. Wait for the run to create a **draft release** containing `Facebook_536.0.0_FollowingOnly_Glow_v1.3.1.ipa`.

The resulting IPA is pseudo-signed for **TrollStore/AppSync**. For a normal developer-signed installation, remove Cyan's `-s` flag and sign the complete app with a matching provisioning profile.

Local source checks:

```sh
scripts/test-following-only.sh
scripts/build-following-only.sh
scripts/validate-facebook-ipa.sh /path/to/Facebook-536.0.0.ipa
```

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

## Original Glow build notes
> [!NOTE]
> If this your first time, complete following steps before starting:
>
> 1. Fork this repository using the fork button on the top right
> 2. On your forked repository, go to **Actions** tab and click **I understand my workflows, go ahead and enable them**.

<ol>
  <li>Click on <strong>Sync fork</strong>, and if your branch is out-of-date, click on <strong>Update branch</strong>.</li>
  <li>Navigate to the <strong>Actions tab</strong> in your forked repository and select <strong>Build Facebook Following Only</strong>.</li>
  <li>Click the <strong>Run workflow</strong> button located on the right side.</li>
  <li>Prepare a decrypted Facebook 536.0.0 (810658357) .ipa file, then paste its direct-download URL in the provided field.</li>
  <li><strong>NOTE:</strong> Make sure to provide a direct download link to the file, not a link to a webpage. Otherwise, the process will fail.</li>
  <li>You can change the display name if desired. The bundle ID remains <code>com.facebook.Facebook</code> because the runtime guard is intentionally exact.</li>
  <li>Make sure all inputs are correct, then click <strong>Run workflow</strong> to start the process.</li>
  <li>Wait for the build to finish. You can download <strong>Glow for Facebook</strong> app from the releases section of your forked repo. (If you can't find the releases section, go to your forked repo and add /releases to the URL, i.e., github.com/user/Glow/releases.)</li>
</ol>
