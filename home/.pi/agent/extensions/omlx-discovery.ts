import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const BASE_URL = process.env.OMLX_BASE_URL ?? "http://localhost:42069/v1";
const API_KEY = process.env.OMLX_API_KEY ?? "omlx";
const NON_CHAT = /\b(embed(ding)?|rerank(er)?|markitdown|whisper|tts)\b/i;

type DiscoveredModel = {
	id: string;
	name: string;
	reasoning: boolean;
	input: ("text" | "image")[];
	cost: { input: number; output: number; cacheRead: number; cacheWrite: number };
	contextWindow: number;
	maxTokens: number;
};

const GUESSED_MODEL_DEFAULTS: Omit<DiscoveredModel, "id" | "name"> = {
	reasoning: false,
	input: ["text"],
	cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
	contextWindow: 128000,
	maxTokens: 16384,
};

async function fetchOmlxModels(): Promise<DiscoveredModel[]> {
	const res = await fetch(`${BASE_URL}/models`, {
		headers: { Authorization: `Bearer ${API_KEY}` },
		signal: AbortSignal.timeout(3000),
	});
	if (!res.ok) throw new Error(`omlx /v1/models: HTTP ${res.status}`);
	const body = (await res.json()) as {
		data?: { id?: string; max_model_len?: number | null }[];
	};
	if (!Array.isArray(body?.data)) throw new Error("omlx /v1/models: bad body");
	return body.data
		.filter((m) => typeof m?.id === "string" && m.id && !NON_CHAT.test(m.id))
		.map((m) => ({
			...GUESSED_MODEL_DEFAULTS,
			id: m.id as string,
			name: m.id as string,
			contextWindow: m.max_model_len ?? GUESSED_MODEL_DEFAULTS.contextWindow,
			maxTokens: m.max_model_len ?? GUESSED_MODEL_DEFAULTS.maxTokens,
		}));
}

export default async function (pi: ExtensionAPI) {
	// Await inside the factory so pi waits for discovery before startup
	// finishes (docs: register discovered models in the factory, not
	// session_start).
	try {
		const models = await fetchOmlxModels();
		if (!models.length) return;
		pi.registerProvider("omlx", {
			name: "oMLX (local)",
			baseUrl: BASE_URL,
			api: "openai-completions",
			apiKey: API_KEY,
			models,
			refreshModels: async () => fetchOmlxModels(),
		});
	} catch {
	}
}
