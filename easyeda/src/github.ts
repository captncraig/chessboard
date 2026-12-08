/**
 * Minimal GitHub REST client that writes several files in one commit using the
 * Git Data API (blobs -> tree -> commit -> ref update).
 *
 * Requests go through `eda.sys_ClientUrl.request`, which needs the extension's
 * "External Interactions" permission. api.github.com allows CORS, so no proxy is needed.
 */

export interface RepoTarget {
	owner: string;
	repo: string;
	branch: string;
	token: string;
}

export interface CommitFile {
	/** Path relative to the repository root. */
	path: string;
	data: Blob;
}

export interface CommitResult {
	sha: string;
	url: string;
	deleted: Array<string>;
}

const API = 'https://api.github.com';

async function call<T>(target: RepoTarget, method: 'GET' | 'POST' | 'PATCH', path: string, body?: unknown): Promise<T> {
	const url = `${API}/repos/${encodeURIComponent(target.owner)}/${encodeURIComponent(target.repo)}${path}`;
	const res = await eda.sys_ClientUrl.request(url, method, body === undefined ? undefined : JSON.stringify(body), {
		headers: {
			'Accept': 'application/vnd.github+json',
			'Authorization': `Bearer ${target.token}`,
			'Content-Type': 'application/json',
			'X-GitHub-Api-Version': '2022-11-28',
		},
	});
	if (!res.ok) {
		let detail = '';
		try {
			detail = ((await res.json()) as { message?: string }).message ?? '';
		}
		catch {}
		throw new GitHubError(res.status, `${method} ${path} failed: ${res.status} ${detail}`.trim());
	}
	return (await res.json()) as T;
}

export class GitHubError extends Error {
	constructor(public status: number, message: string) {
		super(message);
	}
}

function encodeRef(branch: string): string {
	return branch.split('/').map(encodeURIComponent).join('/');
}

async function blobToBase64(blob: Blob): Promise<string> {
	const bytes = new Uint8Array(await blob.arrayBuffer());
	let binary = '';
	const chunk = 0x8000;
	for (let i = 0; i < bytes.length; i += chunk) {
		binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
	}
	return btoa(binary);
}

/** Lists the paths of all files under `dir` on the branch's current tree. */
async function listFilesUnder(target: RepoTarget, treeSha: string, dir: string): Promise<Array<string>> {
	const tree = await call<{ tree: Array<{ path: string; type: string }>; truncated: boolean }>(
		target,
		'GET',
		`/git/trees/${treeSha}?recursive=1`,
	);
	const prefix = `${dir.replace(/\/+$/, '')}/`;
	return tree.tree.filter(e => e.type === 'blob' && e.path.startsWith(prefix)).map(e => e.path);
}

/**
 * Commits `files` to the target branch. When `replaceDir` is given, any other file under
 * that directory is deleted in the same commit, so the folder is an exact snapshot.
 */
export async function commitFiles(
	target: RepoTarget,
	files: Array<CommitFile>,
	message: string,
	replaceDir?: string,
	onProgress?: (step: string) => void,
): Promise<CommitResult> {
	onProgress?.('Reading branch');
	const ref = await call<{ object: { sha: string } }>(target, 'GET', `/git/ref/heads/${encodeRef(target.branch)}`);
	const parentSha = ref.object.sha;
	const parent = await call<{ tree: { sha: string } }>(target, 'GET', `/git/commits/${parentSha}`);

	const entries: Array<{ path: string; mode: '100644'; type: 'blob'; sha: string | null }> = [];
	for (const file of files) {
		onProgress?.(`Uploading ${file.path}`);
		const blob = await call<{ sha: string }>(target, 'POST', '/git/blobs', {
			content: await blobToBase64(file.data),
			encoding: 'base64',
		});
		entries.push({ path: file.path, mode: '100644', type: 'blob', sha: blob.sha });
	}

	const deleted: Array<string> = [];
	if (replaceDir) {
		const keep = new Set(files.map(f => f.path));
		for (const path of await listFilesUnder(target, parent.tree.sha, replaceDir)) {
			if (!keep.has(path)) {
				entries.push({ path, mode: '100644', type: 'blob', sha: null });
				deleted.push(path);
			}
		}
	}

	onProgress?.('Creating commit');
	const tree = await call<{ sha: string }>(target, 'POST', '/git/trees', { base_tree: parent.tree.sha, tree: entries });
	if (tree.sha === parent.tree.sha) {
		throw new NoChangesError();
	}
	const commit = await call<{ sha: string; html_url: string }>(target, 'POST', '/git/commits', {
		message,
		tree: tree.sha,
		parents: [parentSha],
	});
	await call(target, 'PATCH', `/git/refs/heads/${encodeRef(target.branch)}`, { sha: commit.sha, force: false });
	return { sha: commit.sha, url: commit.html_url, deleted };
}

export class NoChangesError extends Error {
	constructor() {
		super('The exported files are identical to what is already on the branch.');
	}
}
