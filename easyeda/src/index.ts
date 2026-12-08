/**
 * Export to GitHub: an EasyEDA Pro extension that generates the fabrication and
 * documentation outputs for the open project and commits them to a GitHub repo.
 *
 * Functions exported here are referenced by name from `headerMenus` in extension.json.
 * API reference: https://prodocs.easyeda.com/en/api/guide/
 */
import type { RepoTarget } from './github';
import { exportAll } from './exports';
import { commitFiles, GitHubError, NoChangesError } from './github';

const KEY = {
	repo: 'repo',
	branch: 'branch',
	folder: 'folder',
	token: 'token',
} as const;

const DEFAULTS = {
	repo: 'captncraig/chessboard',
	branch: 'master',
	// {project} is replaced with a slug of the EasyEDA project name.
	folder: 'hardware/{project}',
};

const TITLE = 'Export to GitHub';

// eslint-disable-next-line unused-imports/no-unused-vars
export function activate(status?: 'onStartupFinished', arg?: string): void {}

function get(key: string): string {
	const value = eda.sys_Storage.getExtensionUserConfig(key);
	return typeof value === 'string' ? value : '';
}

function prompt(label: string, hint: string, value: string, type: 'text' | 'password' = 'text'): Promise<string | undefined> {
	return new Promise((resolve) => {
		eda.sys_Dialog.showInputDialog(label, hint, TITLE, type, value, undefined, (v: unknown) => {
			resolve(typeof v === 'string' ? v : undefined);
		});
	});
}

function confirm(content: string, ok: string): Promise<boolean> {
	return new Promise((resolve) => {
		eda.sys_Dialog.showConfirmationMessage(content, TITLE, ok, 'Cancel', clicked => resolve(clicked));
	});
}

function info(content: string): void {
	eda.sys_Dialog.showInformationMessage(content, TITLE);
}

function slug(name: string): string {
	return name.trim().toLowerCase().replace(/[^a-z0-9._-]+/g, '-').replace(/^-+|-+$/g, '') || 'board';
}

/** Menu: Settings... Asks for repository, branch, folder and token. */
export async function configure(): Promise<boolean> {
	const repo = await prompt('Repository (owner/name)', '', get(KEY.repo) || DEFAULTS.repo);
	if (repo === undefined)
		return false;
	if (!/^[\w.-]+\/[\w.-]+$/.test(repo.trim())) {
		info(`"${repo}" is not in owner/name form.`);
		return false;
	}
	const branch = await prompt('Branch to commit to', 'The branch must already exist.', get(KEY.branch) || DEFAULTS.branch);
	if (branch === undefined)
		return false;
	const folder = await prompt(
		'Folder in the repository',
		'{project} becomes the EasyEDA project name. Everything else in this folder is replaced on each export.',
		get(KEY.folder) || DEFAULTS.folder,
	);
	if (folder === undefined)
		return false;
	const hasToken = get(KEY.token) !== '';
	const token = await prompt(
		'GitHub token',
		`Fine-grained token for this repository only, with "Contents: Read and write".${hasToken ? ' Leave blank to keep the saved token.' : ''}`,
		'',
		'password',
	);
	if (token === undefined)
		return false;

	await eda.sys_Storage.setExtensionUserConfig(KEY.repo, repo.trim());
	await eda.sys_Storage.setExtensionUserConfig(KEY.branch, branch.trim() || DEFAULTS.branch);
	await eda.sys_Storage.setExtensionUserConfig(KEY.folder, folder.trim().replace(/^\/+|\/+$/g, '') || DEFAULTS.folder);
	if (token.trim())
		await eda.sys_Storage.setExtensionUserConfig(KEY.token, token.trim());
	if (!get(KEY.token)) {
		info('No token saved. Export to GitHub needs one.');
		return false;
	}
	return true;
}

/** Menu: Forget token. */
export async function forgetToken(): Promise<void> {
	await eda.sys_Storage.setExtensionUserConfig(KEY.token, '');
	info('The saved GitHub token was removed.');
}

/** Menu: Export to GitHub... */
export async function exportToGitHub(): Promise<void> {
	if ((!get(KEY.token) || !get(KEY.repo)) && !(await configure()))
		return;

	const [owner, repo] = get(KEY.repo).split('/');
	const target: RepoTarget = { owner, repo, branch: get(KEY.branch) || DEFAULTS.branch, token: get(KEY.token) };

	const project = await eda.dmt_Project.getCurrentProjectInfo();
	if (!project) {
		info('Open a project first.');
		return;
	}
	const folder = (get(KEY.folder) || DEFAULTS.folder).replaceAll('{project}', slug(project.friendlyName));

	const message = await prompt(
		'Commit message',
		`Files go to ${target.owner}/${target.repo}, branch ${target.branch}, folder ${folder}/.`,
		`Update ${project.friendlyName} exports from EasyEDA`,
	);
	if (message === undefined || !message.trim())
		return;

	const bar = eda.sys_LoadingAndProgressBar;
	try {
		const { files, failures } = await exportAll((label, i, total) => {
			bar.showProgressBar(Math.round((i / total) * 60), `Exporting ${label}`);
		});

		if (files.length === 0) {
			bar.destroyProgressBar();
			info(`Nothing was exported.\n\n${failures.map(f => `${f.label}: ${f.reason}`).join('\n')}`);
			return;
		}
		if (failures.length > 0) {
			bar.destroyProgressBar();
			const ok = await confirm(
				`These exports failed:\n${failures.map(f => `- ${f.label}: ${f.reason}`).join('\n')}\n\n`
				+ `Commit the ${files.length} that worked? Older copies of the failed files stay in the repository.`,
				'Commit anyway',
			);
			if (!ok)
				return;
		}

		bar.showProgressBar(65, 'Committing to GitHub');
		const result = await commitFiles(
			target,
			files.map(f => ({ path: `${folder}/${f.name}`, data: f.data })),
			message.trim(),
			// Only prune stale files when everything exported, so a failed export never deletes the last good copy.
			failures.length === 0 ? folder : undefined,
			step => bar.showProgressBar(80, step),
		);
		bar.destroyProgressBar();

		const lines = [
			`Committed ${files.length} files to ${target.branch} (${result.sha.slice(0, 7)}).`,
			...files.map(f => `- ${folder}/${f.name}`),
		];
		if (result.deleted.length > 0)
			lines.push('', 'Removed:', ...result.deleted.map(p => `- ${p}`));
		lines.push('', result.url);
		info(lines.join('\n'));
	}
	catch (err) {
		bar.destroyProgressBar();
		info(explain(err));
	}
}

function explain(err: unknown): string {
	if (err instanceof NoChangesError)
		return err.message;
	if (err instanceof GitHubError) {
		if (err.status === 401)
			return 'GitHub rejected the token (401). It may have expired. Use Settings... to enter a new one.';
		if (err.status === 403)
			return `GitHub refused the request (403). Check that the token has "Contents: Read and write" on this repository.\n\n${err.message}`;
		if (err.status === 404)
			return `Repository or branch not found (404). Check Settings..., and that the token can see this repository.\n\n${err.message}`;
		if (err.status === 422)
			return `GitHub rejected the commit (422). Someone may have pushed to the branch at the same moment; try again.\n\n${err.message}`;
		return err.message;
	}
	const msg = err instanceof Error ? err.message : String(err);
	return `${msg}\n\nIf this mentions permissions, enable "External Interactions" for this extension in Extension Manager.`;
}
