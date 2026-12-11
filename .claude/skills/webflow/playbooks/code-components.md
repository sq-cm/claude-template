# Code components and the Webflow CLI

React is allowed only inside the `webflow library share` Code Components workflow: no SPAs, no client-side routing, no standalone bundlers, no state libraries beyond component-local state.

A helper writes the local files. Deploying (`webflow library share`, `webflow cloud deploy`) runs in the main session, and only after the user types the confirmation word (SKILL.md § Hard rules).

## Code components

| Step | External skill | What it does |
|---|---|---|
| Set up | **local-dev-setup** | Project structure, Webflow CLI packages, `webflow.json`, optional starter component |
| Scaffold | **component-scaffold** | React component, `.webflow.tsx` definition and CSS module files; checks prerequisites |
| Convert | **convert-component** | Maps TypeScript props to Webflow's 11 prop types, flags patterns that won't work, outputs the definition and the source changes it needs |
| Review | **component-audit** | Hard-coded props, Context anti-patterns, Shadow DOM gaps, SSR safety |
| Before deploy | **pre-deploy-check** | `webflow.json`, packages, prop types, SSR safety, Shadow DOM decorator set-up, the 50 MB bundle limit |
| Deploy | **deploy-guide** | `webflow library share`: pre-flight, auth, run, check in the Designer |
| Fix a failed deploy | **troubleshoot-deploy** | Matches the error to a catalogue (auth, build, bundle, runtime) and gives the fix steps |

Run `code-minimalism-review` and `code-quality-review` on the component before **pre-deploy-check**.

## Webflow CLI

| Job | External skill | Commands |
|---|---|---|
| Code components | **webflow-cli:code-component** | `webflow library bundle`, `webflow library share`; CI/CD patterns |
| Designer Extensions | **webflow-cli:designer-extension** | `webflow extension list/init/serve/bundle` |
| DevLink | **webflow-cli:devlink** | `webflow devlink sync`: Webflow components as typed React files for Next.js or React projects |
| Webflow Cloud | **webflow-cli:cloud** | `webflow cloud init/build/deploy` for full-stack apps (Astro, Next.js) |
| CLI errors | **webflow-cli:troubleshooter** | `--version`, `--help`, `--verbose`, `--debug-bundler` |

Webflow Cloud apps can hold server code; anything beyond the Webflow side (databases, back-end APIs) is out of scope and goes to the user.
