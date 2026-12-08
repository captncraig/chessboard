/**
 * Generates every fabrication/documentation output for the open project.
 *
 * Each export runs on its own, so one failing API (they are all marked beta by EasyEDA)
 * does not stop the rest. Failures are reported back to the user instead.
 */

export interface ExportedFile {
	/** File name inside the export folder. */
	name: string;
	data: File;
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
		run: base => eda.pcb_ManufactureData.getNetlistFile(base, NETLIST_EASYEDA_PRO),
	},
	{
		label: 'Schematic PDF',
		base: 'schematic',
		ext: '.pdf',
		run: async (base) => {
			// getPdfFile is the newer API (alpha); getExportDocumentFile is the older one,
			// deprecated since EDA v4.1. Try the new one first and fall back.
			try {
				const file = await eda.sch_ManufactureData.getPdfFile(base, undefined, 'All Schematic', { outputMethod: 'Merged sheet' });
				if (file)
					return file;
			}
			catch {}
			return eda.sch_ManufactureData.getExportDocumentFile(base, DOC_PDF, undefined, 'All Schematic', { outputMethod: 'Merged sheet' });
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
	return { files, failures };
}
