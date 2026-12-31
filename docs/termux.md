# On a phone or tablet, in Termux

Termux from [F-Droid](https://f-droid.org/packages/com.termux/) or
[its GitHub page](https://github.com/termux/termux-app/releases) (Google Play's is another build).

## Make the film

```sh
pkg update -y && pkg upgrade -y
pkg install -y git nim clang ffmpeg libx11
nimble install -y retroui

git clone https://github.com/foxoman/retroui-film
cd retroui-film
termux-wake-lock                          # Android lets it work with the screen off
nim c -d:release -d:useMalloc -d:retroNoSystemFont --parallelBuild:2 starter.nim
./starter still 200
./starter make starter.mp4
termux-wake-unlock
```

Start with `starter.nim`, as here; then `film.nim` the same way. To see a picture or the film in the
phone's own apps, let Termux at the storage once (`termux-setup-storage`, then Allow) and copy it
there: `cp starter.mp4 ~/storage/movies/`.

- **"[Process completed (signal 9)]"**: Android stopped the build. Keep Termux in front, use
  `--parallelBuild:1`, and on Android 14 or newer turn on *Settings > Developer options > Disable child
  process restrictions*.
- **Slow?** Let GitHub draw it: change the code on the phone, `git push`, and the films are in the
  run's artifacts, or on a release after a version tag.
- **Editing on the phone**: `pkg install nano`, then `nano starter.nim`; look at `still` pictures, not
  at whole films.

## Put a film of yours on GitHub

A new folder with your app, the studio and your film, then a new repository:

```sh
pkg install -y gh
gh auth status || gh auth login -h github.com -p https -w -s workflow
gh auth setup-git

cd ~ && mkdir myapp-film && cd myapp-film
cp ../retroui-film/studio.nim ../retroui-film/.gitignore .
mkdir -p .github/workflows
cp ../retroui-film/docs/film-for-your-app.yml .github/workflows/film.yml
# now your app's files and myfilm.nim (another name: change FILM in film.yml)

git init -b main
git add -A
git commit -m "The film of my app"
gh repo create myapp-film --public --source=. --remote=origin --push
git tag v1.0 && git push origin v1.0      # GitHub makes the film and puts it on the release v1.0
gh run watch                              # its progress
```

`git commit` asks who you are the first time: `git config --global user.name "You"` and
`git config --global user.email you@example.com`. Without `-s workflow` GitHub refuses a push that has a
workflow in it.
