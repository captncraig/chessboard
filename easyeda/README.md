# Export to GitHub (EasyEDA Pro extension)

Adds a **GitHub** menu to the EasyEDA Pro schematic and PCB editors. **Export to GitHub...** generates these
files for the open project and commits them to this repository in one commit:

| File | Source |
| --- | --- |
| `gerber.zip` | `pcb_ManufactureData.getGerberFile()`, same defaults as the editor's one-click Gerber export |
| `bom.csv` | `pcb_ManufactureData.getBomFile()` |
| `pick-and-place.csv` | `pcb_ManufactureData.getPickAndPlaceFile()`, millimetres |
| `netlist.*` | `getNetlistFile()`, trying the PCB and then the schematic, in a few netlist formats |
| `schematic.pdf` | `sch_ManufactureData.getPdfFile()` (or `getExportDocumentFile()`). With several schematics EasyEDA returns a zip; the extension merges it into one PDF, sorted by schematic name |
| `project.epro2` | `sys_FileManager.getProjectFile()` |
| `board-top.svg`, `board-bottom.svg` | Rendered from the Gerbers with [tracespace](https://github.com/tracespace/tracespace), so they show what will be fabricated. GitHub displays them inline |

By default they go to `hardware/<project-name>/` on `master`. The folder is a snapshot: files in it that the
export didn't produce are deleted in the same commit. If any export fails you're asked whether to commit the
rest, and nothing is deleted in that case.

## Install

1. Build it (below) or download the `.eext` from the **EasyEDA extension** workflow run's artifacts.
2. In EasyEDA Pro: **Advanced → Extension Manager → Import**, pick the `.eext`.
3. In Extension Manager, click the extension and enable **External Interactions**. Without it, the
   requests to GitHub are blocked.
4. Make a [fine-grained token](https://github.com/settings/personal-access-tokens/new) with access to
   **only this repository** and **Contents: Read and write**. Nothing else is needed.
5. **GitHub → Settings...** in the PCB editor: confirm repository, branch and folder, and paste the token.

**GitHub → Forget token** clears the saved token. EasyEDA's docs don't say how extension storage is
protected, which is why the token should be scoped this narrowly.

## Build

```sh
cd easyeda
npm install
npm run build   # writes build/dist/chessboard-github-export_v<version>.eext
```

`npx tsc --noEmit` type-checks against `@jlceda/pro-api-types`; `npm run lint` runs ESLint.

## Notes

- Every EasyEDA export API used here is marked beta, so an EasyEDA update may break one. Each export runs
  separately and failures are listed by name.
- `project.epro2` is binary: the repository keeps snapshots of it, but diffs aren't readable.
- The build tooling (`build/`, `config/`) comes from [easyeda/pro-api-sdk](https://github.com/easyeda/pro-api-sdk)
  under Apache-2.0 (`LICENSE-SDK`). `npm run update:check` checks it for SDK updates.
