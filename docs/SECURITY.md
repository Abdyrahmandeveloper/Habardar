# Security & incident notes

## What was in the repository (and is not anymore)

Earlier commits contained material that must never be public:

| Item | Why it is sensitive |
| --- | --- |
| `eval "$(ssh-agent -s)"`, `eval "$(ssh-agent -s)".pub` | A private OpenSSH key (and its public half) copied into the repo. |
| `railway/session.json` | Live `rws_access`, `rws_refresh`, `rws_session` cookies. |
| `railway/*.har` | Full HTTP traces including the same cookies. |
| `railway/passengers.json` | Real passenger data, including passport number. |
| `railway/*` scratch scripts | Local scraping experiments, debug dumps and payloads. |

The files have been deleted from the working tree/HEAD and `.gitignore` now
blocks them. **Deleting them from HEAD does not remove them from history**: the
history rewrite below is still required by the repository owner.

## Actions only the owner can perform

1. **Revoke the SSH key.** Add the key fingerprint to
   `https://github.com/settings/keys` and delete it, then create a new key:

   ```bash
   ssh-keygen -t ed25519 -C "your@email" -f ~/.ssh/id_ed25519_demiryol
   # never name the private key after a command; never copy it into a repo
   ```

   Also check GitHub → Settings → Sessions, deploy keys, and any grant the key
   could have reached.

2. **Invalidate the railway session.** Cookies in the old commits can still be
   valid. Sign in to `railway.gov.tm` and use "sign out on all devices" (or wait
   for the refresh token to expire), which rotates `rws_session`.

3. **Purge history** (destructive; do it on a clone and coordinate with every
   collaborator):

   ```bash
   pip install git-filter-repo
   git clone <repo> demiryol-clean && cd demiryol-clean
   ../scripts/purge_git_secrets.sh
   git push --force-with-lease origin main
   ```

   Every collaborator must re-clone afterwards, and any fork/mirror must be
   cleaned separately.

4. **Turn on protection:** GitHub secret scanning + push protection, and branch
   protection requiring the CI `Analyze & test` job.

## Rules going forward

- Never commit `android/key.properties`, keystores, `.env`, `.dev.vars`, HAR
  files, captured RSC payloads, cookie jars or `passengers.json` — all are in
  `.gitignore`.
- Session cookies and passenger data live only in OS-private storage
  (`PersistCookieJar` + `flutter_secure_storage`), never in the repo.
- Rotate any credential that has ever been committed, even briefly.
