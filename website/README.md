# KaasuWise website

Next.js, React Three Fiber and Rapier.

    npm install
    npm run dev      # http://localhost:3000
    npm run build    # production build

| To change | Edit |
| --- | --- |
| Name in "Made with ♥ by …", store links | `src/lib/site.ts` |
| Headlines and text | `src/components/` |
| Colours | top of `src/app/globals.css` (3D colours, including the silver coins: top of `src/three/coin.ts`) |
| Screens inside the 3D phone | `src/phone/screens.ts` |
| Numbers shown in the phone | `src/lib/demo.ts` |
| Where the phone and coin move on scroll | `choreography()` in `src/three/StageScene.tsx` |
