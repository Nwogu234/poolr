# Welcome slide drawings

The people on the member app's three welcome slides (`apps/member/assets/onboarding/`)
are built from [Open Peeps](https://www.openpeeps.com/) by Pablo Stanley (CC0, free for
any use), through the [react-peeps](https://github.com/CeamKrier/react-peeps) package (MIT).

To change them: edit the `scenes` in `compose.js` (pose, face, hair, skin and clothes
colour, position, size), then

    npm install --ignore-scripts
    node compose.js      # writes scene_*.svg here
    node png.js          # writes the three PNGs into the app (needs Playwright)

Clothes use Poolr blues only; skin tones vary.
