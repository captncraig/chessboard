/**
 * Generates every fabrication/documentation output for the open project.
 *
 * Each export runs on its own, so one failing API (they are all marked beta by EasyEDA)
 * does not stop the rest. Failures are reported back to the user instead.
 */
import { renderBoardSvgs, toSinglePdf } from './postprocess';

export interface ExportedFile {
	/** File name inside the export folder. */
	name: string;
	data: Blob;
}

export interface ExportFailure {
	label: string;
	reason: string;
}

interface ExportJob {
	label: string;
	/** Base name, without extension. */
	base: string;
	/** Extension to add if EasyEDA returns a name without one. */
	ext: string;
	run: (base: string) => Promise<File | undefined>;
}

// String values of EasyEDA enums. Using the literals avoids relying on the enum objects
// being present as globals at runtime.
const NETLIST_EASYEDA_PRO = 'EasyEDA' as ESYS_NetlistType;
const NETLIST_JLCEDA_PRO = 'JLCEDA' as ESYS_NetlistType;
const UNIT_MM = 'mm' as ESYS_Unit.MILLIMETER;
const DOC_PDF = 'PDF' as ESCH_ExportDocumentFileType;

const JOBS: Array<ExportJob> = [
	{
		label: 'Gerber',
		base: 'gerber',
		ext: '.zip',
		// Defaults match the editor's one-click "PCB Fabrication File (Gerber)" export.
		run: base => eda.pcb_ManufactureData.getGerberFile(base),
	},
	{
		label: 'BOM',
		base: 'bom',
		ext: '.csv',
		run: base => eda.pcb_ManufactureData.getBomFile(base, 'csv'),
	},
	{
		label: 'Pick and place',
		base: 'pick-and-place',
		ext: '.csv',
		run: base => eda.pcb_ManufactureData.getPickAndPlaceFile(base, 'csv', UNIT_MM),
	},
	{
		label: 'Netlist',
		base: 'netlist',
		ext: '.enet',
		// The PCB call with the EasyEDA type returned nothing in practice, so try the
		// variants the docs show, from the PCB first and then from the schematic.
		run: async (base) => {
			const attempts: Array<() => Promise<File | undefined>> = [
				() => eda.pcb_ManufactureData.getNetlistFile(base),
				() => eda.pcb_ManufactureData.getNetlistFile(base, NETLIST_JLCEDA_PRO),
				() => eda.pcb_ManufactureData.getNetlistFile(base, NETLIST_EASYEDA_PRO),
				() => eda.sch_ManufactureData.getNetlistFile(base),
				() => eda.sch_ManufactureData.getNetlistFile(base, NETLIST_JLCEDA_PRO),
				() => eda.sch_ManufactureData.getNetlistFile(base, NETLIST_EASYEDA_PRO),
			];
			let lastError: unknown;
			for (const attempt of attempts) {
				try {
					const file = await attempt();
					if (file && file.size > 0)
						return file;
				}
				catch (err) {
					lastError = err;
				}
			}
			if (lastError)
				throw lastError;
			return undefined;
		},
	},
	{
		label: 'Schematic PDF',
		base: 'schematic',
		ext: '.pdf',
		run: async (base) => {
			// getPdfFile is the newer API (alpha); getExportDocumentFile is the older one,
			// deprecated since EDA v4.1. Try the new one first and fall back.
			let file: File | undefined;
			try {
				file = await eda.sch_ManufactureData.getPdfFile(base, undefined, 'All Schematic', { outputMethod: 'Merged sheet' });
			}
			catch {}
			file ??= await eda.sch_ManufactureData.getExportDocumentFile(base, DOC_PDF, undefined, 'All Schematic', { outputMethod: 'Merged sheet' });
			if (!file)
				return undefined;
			// With several schematics in the project EasyEDA returns a zip of PDFs; merge them.
			const { pdf } = await toSinglePdf(file);
			return new File([pdf], `${base}.pdf`, { type: 'application/pdf' });
		},
	},
	{
		label: 'Project file',
		base: 'project',
		ext: '.epro2',
		run: base => eda.sys_FileManager.getProjectFile(base, undefined, 'epro2'),
	},
];

function fileNameFor(job: ExportJob, file: File): string {
	const returned = file.name?.trim();
	const ext = returned && returned.includes('.') ? returned.slice(returned.lastIndexOf('.')) : job.ext;
	return `${job.base}${ext.toLowerCase()}`;
}

function describe(err: unknown): string {
	if (err instanceof Error)
		return err.message;
	return String(err);
}

export async function exportAll(onProgress?: (label: string, index: number, total: number) => void): Promise<{
	files: Array<ExportedFile>;
	failures: Array<ExportFailure>;
}> {
	const files: Array<ExportedFile> = [];
	const failures: Array<ExportFailure> = [];
	for (const [i, job] of JOBS.entries()) {
		onProgress?.(job.label, i, JOBS.length);
		try {
			const file = await job.run(job.base);
			if (file)
				files.push({ name: fileNameFor(job, file), data: file });
			else
				failures.push({ label: job.label, reason: 'EasyEDA returned no file' });
		}
		catch (err) {
			failures.push({ label: job.label, reason: describe(err) });
		}
	}

	// Board renders, drawn from the Gerbers so they match what gets fabricated.
	const gerber = files.find(f => f.name === 'gerber.zip');
	if (gerber) {
		onProgress?.('Board images', JOBS.length, JOBS.length + 1);
		try {
			const { top, bottom } = await renderBoardSvgs(gerber.data);
			files.push({ name: 'board-top.svg', data: top }, { name: 'board-bottom.svg', data: bottom });
		}
		catch (err) {
			failures.push({ label: 'Board images', reason: describe(err) });
		}
	}
	return { files, failures };
}
