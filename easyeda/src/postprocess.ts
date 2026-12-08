/**
 * Turns EasyEDA's raw outputs into files that read well on GitHub:
 * - a single schematic PDF, even when EasyEDA returns a zip with one PDF per schematic
 * - top and bottom board renders (SVG) drawn from the Gerbers with tracespace
 */
import { plot, read, renderBoard, renderLayers, stringifySvg } from '@tracespace/core';
import JSZip from 'jszip';
import { PDFDocument } from 'pdf-lib';

async function startsWith(blob: Blob, magic: string): Promise<boolean> {
	const head = new Uint8Array(await blob.slice(0, magic.length).arrayBuffer());
	return [...magic].every((c, i) => head[i] === c.charCodeAt(0));
}

/** "SCH_ControllerShield_2026-12-08.pdf" -> "ControllerShield" */
function sheetName(path: string): string {
	return path.split('/').pop()!.replace(/\.pdf$/i, '').replace(/^SCH_/, '').replace(/_\d{4}-\d{2}-\d{2}$/, '');
}

/**
 * Returns one PDF. If EasyEDA produced a zip of PDFs (it does when the project has several
 * schematics), they are merged into one, sorted by schematic name.
 */
export async function toSinglePdf(file: Blob): Promise<{ pdf: Blob; sheets: Array<string> }> {
	if (await startsWith(file, '%PDF'))
		return { pdf: file, sheets: [] };
	if (!(await startsWith(file, 'PK')))
		throw new Error('Schematic export was neither a PDF nor a zip');

	const zip = await JSZip.loadAsync(await file.arrayBuffer());
	const entries = Object.values(zip.files)
		.filter(e => !e.dir && /\.pdf$/i.test(e.name))
		.sort((a, b) => sheetName(a.name).localeCompare(sheetName(b.name), undefined, { numeric: true }));
	if (entries.length === 0)
		throw new Error('Schematic zip contained no PDFs');

	const merged = await PDFDocument.create();
	for (const entry of entries) {
		const src = await PDFDocument.load(await entry.async('uint8array'));
		const pages = await merged.copyPages(src, src.getPageIndices());
		pages.forEach(p => merged.addPage(p));
	}
	merged.setTitle('Schematics');
	merged.setProducer('EasyEDA Pro via Export to GitHub');
	const bytes = await merged.save();
	return { pdf: new Blob([bytes as Uint8Array<ArrayBuffer>], { type: 'application/pdf' }), sheets: entries.map(e => sheetName(e.name)) };
}

// Gerber/drill extensions EasyEDA writes. The drill drawing (.GDD) and document (.GDL)
// layers are excluded: they're annotations, and the drawing would be mistaken for real holes.
const RENDERABLE = /\.(?:gtl|gbl|g\d+|gto|gbo|gts|gbs|gtp|gbp|gko|gm1|drl)$/i;

/** Renders top and bottom views of the board from a Gerber zip. */
export async function renderBoardSvgs(gerberZip: Blob): Promise<{ top: Blob; bottom: Blob }> {
	const zip = await JSZip.loadAsync(await gerberZip.arrayBuffer());
	const files: Array<File> = [];
	for (const entry of Object.values(zip.files)) {
		const name = entry.name.split('/').pop()!;
		if (!entry.dir && RENDERABLE.test(name))
			files.push(new File([await entry.async('arraybuffer')], name));
	}
	if (files.length === 0)
		throw new Error('No Gerber layers found in the zip');

	const board = renderBoard(renderLayers(plot(await read(files))));
	const svg = (s: string) => new Blob([s], { type: 'image/svg+xml' });
	return { top: svg(stringifySvg(board.top)), bottom: svg(stringifySvg(board.bottom)) };
}
