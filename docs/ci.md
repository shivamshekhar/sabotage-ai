# Continuous integration

What runs on GitHub, when, and how to ask for builds of a pull request.

| Workflow                                                        | Runs on                                   | What it does                                                                                                                            |
| --------------------------------------------------------------- | ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| [ci.yml](../.github/workflows/ci.yml) "Checks"                  | every pull request, and pushes to `main`  | lint and formatting, the asset audit and editor sync, **links in the docs**, every test, and the web, Windows, Linux and Android builds |
| [pr-builds.yml](../.github/workflows/pr-builds.yml) "PR builds" | a pull request, when it has a label below | the web preview on its own address, and downloads of the APK, Windows and Linux builds                                                  |
| [links.yml](../.github/workflows/links.yml) "External links"    | every Monday, and by hand                 | checks the links to other sites (a site that is down must not stop a pull request, so this is not part of the checks)                   |
| [pages.yml](../.github/workflows/pages.yml)                     | push to `main`                            | publishes the web version on GitHub Pages                                                                                               |
| [android-release.yml](../.github/workflows/android-release.yml) | push to `main`                            | builds the signed APK and publishes it in Releases (docs/android.md)                                                                    |

Godot, its export templates and the Android parts are set up by one shared step, `.github/actions/setup-godot` (the Godot download is cached between runs). The Godot version is its `godot-version` input:
change it there, in `pages.yml` and in `android-release.yml` together.

## Asking for builds of a pull request: labels

Put a label on the pull request and the builds are made from the pull request as it would be merged (its changes on top of `main`). They are made **again on every push to the branch while the label stays**; take the label off to stop.
One comment on the pull request lists the web address and the downloads, and is edited each time.

| Label           | Makes                                                                                                                                      |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| `preview-web`   | the web version, at `https://pr-<number>--<your-site>.netlify.app` (and as a download)                                                     |
| `build-apk`     | the Android APK, as a download. It is signed with a throw-away key, so it cannot be installed over the released app (uninstall that first) |
| `build-windows` | the Windows build, as a download                                                                                                           |
| `build-linux`   | the Linux build, as a download                                                                                                             |
| `build-all`     | all four                                                                                                                                   |

- The downloads are **artifacts** of the run (page of the run, under _Artifacts_) and are kept 7 days (`RETENTION_DAYS` in `pr-builds.yml`).
- Every build is a production build (no debug options), as the releases are.
- When the pull request is closed or merged, its web preview is deleted from Netlify.
- Pull requests from **forks** get no builds and no secrets: only a pull request from a branch of this repository can use the labels.
- The labels are made once with `gh label create` (see "Setup" below); only people who can write to the repository can put them on.

## Setup of the web preview (Netlify), once

1. Make a free Netlify account and a site that is not connected to any Git repository (_Add new site > Deploy manually_, or `netlify sites:create`). Its name decides the address: `https://pr-<number>--<name>.netlify.app`.
2. Make a personal access token (_User settings > Applications > Personal access tokens_) and note the site's _Site ID_ (_Site configuration > Site details_).
3. In the GitHub repository: _Settings > Secrets and variables > Actions > New repository secret_: `NETLIFY_AUTH_TOKEN` (the token) and `NETLIFY_SITE_ID` (the site ID).
4. Make the labels: `gh label create preview-web build-apk build-windows build-linux build-all` (one `gh label create <name>` each; any colour).

Without the two secrets the `preview-web` label still builds the web version and offers it as a download, with a warning that says what is missing. The live site (`pages.yml`) is unaffected: a preview is a Netlify "deploy with an alias", never the site's main deploy.

## Checks that must pass

`ci.yml` has four jobs, named **Lint and formatting**, **Links in the docs**, **Tests** and **Web, desktop and phone builds**. To stop anything from being merged while one is red: _Settings > Rules > Rulesets_ (or _Branches > Branch protection_) for `main`, _Require status checks to pass_, and add those four. Keep the names if you rename a job in the file, or the rule waits for a check that never comes.

## Links

`.lychee.toml` holds the settings of the link check. On a pull request only the links to files and headings in this repository are checked (offline, so it never fails because of a site that is down); `links.yml` checks the links to other sites every week.
To check the same before pushing: `lychee --config .lychee.toml --offline "./**/*.md"` ([lychee](https://github.com/lycheeverse/lychee)), or just read the failing job's log.
