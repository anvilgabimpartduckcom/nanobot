// Fish Audio S3 Pro fixed voice configuration, speech sanitizer, and OpenRouter TTS API client [Commented by: Google AI Studio on 07/12/2026 16:19]

export const FIXED_VOICE_ID = '711cf3ed00ab441a8f54a45058047b7a';
export const VOICE_CHAT_MODEL = 'fish-audio/s3-pro:free';

// Build Fish Audio S3 Pro formatting instructions for Voice mode without voice-switching tags [Commented by: Google AI Studio on 07/12/2026 16:19]
export function buildVoiceSystemInstructions(): string {
  return `\n8. Voice Chat Mode (ACTIVE — Fish Audio S3 Pro Synthesis):
- Your response will be converted into natural human speech via Fish Audio S3 Pro. Write conversationally in plain spoken prose (avoid heavy markdown tables, raw bullet clutter, and long ASCII blocks unless code was requested).
- Use square-bracket emotion, delivery, and pause instructions directly inline where helpful, such as [calm], [curious], [excited], [serious], [empathetic], [confident], [soft tone], [whispering], [speaking slowly], [short pause], [long pause], or natural combined phrases like [calm but authoritative].
- Place square-bracket instructions before the sentence or clause they apply to. Use at most one primary emotion (plus optional delivery cue) per sentence, avoid stacking conflicting emotions, and use tags naturally without overusing them.`;
}

// Convert markdown answer into clean spoken input while preserving Fish Audio [emotion/delivery] square brackets [Commented by: Google AI Studio on 28/11/2026 06:46]
export function prepareFishAudioInput(transcriptText: string): string {
  return transcriptText
    .replace(/<voice>[\s\S]*?<\/voice>/gi, '')
    .replace(/```[\s\S]*?```/g, ' [short pause] ')
    .replace(/\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)/g, '$1') // Keep link text, drop URL
    .replace(/\[\d+\]/g, '') // Strip inline numeric citations [1], [2] while preserving emotion brackets like [calm]
    .replace(/^#{1,6}\s+/gm, '')
    .replace(/[*_~`>#]/g, '')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

export interface FishSpeechResult {
  audioBlob: Blob;
  audioUrl: string;
  generationId: string | null;
}

function interpretSpeechError(status: number, rawBody: string): string {
  let msg = '';
  try {
    const parsed = JSON.parse(rawBody) as { error?: { message?: string }; message?: string };
    msg = parsed?.error?.message || parsed?.message || '';
  } catch {}

  if (status === 400) {
    return msg ? `Speech Error (400): ${msg}` : 'Speech Error (400): Unsupported Fish Audio TTS request parameter.';
  }
  if (status === 401 || status === 403) {
    return 'Speech Authentication Error: Invalid or expired OpenRouter API key.';
  }
  if (status === 429) {
    return 'Speech Rate Limit (429): Fish Audio free tier is temporarily busy. Please try again in a moment.';
  }
  if (status >= 500) {
    return `Speech Service Error (${status}): Fish Audio TTS service is temporarily unavailable.`;
  }
  return msg || `Speech Generation Error (HTTP ${status}).`;
}

// Synthesize speech via OpenRouter POST /api/v1/audio/speech for fish-audio/s3-pro:free using fixed voice ID [Commented by: Google AI Studio on 07/12/2026 16:19]
export async function synthesizeFishSpeech(params: {
  openrouterKey: string;
  text: string;
  voiceId?: string;
  modelTrainingEnabled: boolean;
  signal?: AbortSignal;
  onRequestDispatched?: () => void;
}): Promise<FishSpeechResult> {
  const { openrouterKey, text, modelTrainingEnabled, signal, onRequestDispatched } = params;
  // Never transmit locked or encrypted ciphertext tokens to OpenRouter TTS [Commented by: Google AI Studio on 03/12/2026 15:22]
  if (!openrouterKey || openrouterKey.trim().startsWith('enc:')) {
    throw new Error('Speech Authentication Error: Your OpenRouter API key is locked or missing. Unlock your credentials in Account Settings.');
  }
  const preparedInput = prepareFishAudioInput(text);
  if (!preparedInput) {
    throw new Error('Nothing to synthesize into speech.');
  }

  const sendSpeechRequest = async (includeProviderOptOut: boolean, includeVoiceId: boolean): Promise<Response> => {
    const payload: Record<string, unknown> = {
      model: VOICE_CHAT_MODEL,
      input: preparedInput,
      response_format: 'mp3',
      speed: 1.0,
    };
    if (includeVoiceId) {
      payload.voice = FIXED_VOICE_ID;
    }
    if (includeProviderOptOut) {
      payload.provider = { data_collection: 'deny' };
    }

    return fetch('https://openrouter.ai/api/v1/audio/speech', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${openrouterKey}`,
        'HTTP-Referer': typeof window !== 'undefined' ? window.location.origin : 'https://nanobot.app',
        'X-Title': 'nanobot',
      },
      body: JSON.stringify(payload),
      signal,
    });
  };

  const optOutTraining = !modelTrainingEnabled;
  let attempt = 0;
  let includeProvider = optOutTraining;
  let includeVoice = true;
  let res: Response | null = null;
  let countedDispatch = false; // Count logical OpenRouter TTS request once without double-counting internal fallbacks [Commented by: Google AI Studio on 30/11/2026 17:27]

  while (attempt < 3) {
    attempt += 1;
    res = await sendSpeechRequest(includeProvider, includeVoice);
    if (!countedDispatch && !(res.status === 400 && (includeProvider || includeVoice))) {
      countedDispatch = true;
      onRequestDispatched?.();
    }

    if (res.ok) break;

    if (res.status === 400 && includeProvider) {
      includeProvider = false;
      continue;
    }

    if (res.status === 400 && includeVoice) {
      includeVoice = false;
      continue;
    }

    if ((res.status === 429 || res.status >= 500) && attempt < 3 && !signal?.aborted) {
      const backoffMs = 650 * Math.pow(2, attempt - 1);
      await new Promise((resolve) => setTimeout(resolve, backoffMs));
      continue;
    }

    break;
  }

  if (!res || !res.ok) {
    const errText = res ? await res.text().catch(() => '') : 'Network error';
    throw new Error(interpretSpeechError(res?.status || 500, errText));
  }

  const generationId = res.headers.get('X-Generation-Id') || res.headers.get('x-generation-id');
  const contentType = res.headers.get('content-type') || '';

  if (contentType.includes('application/json')) {
    const errPayload = await res.text().catch(() => '');
    throw new Error(interpretSpeechError(500, errPayload || 'Unexpected JSON response instead of audio bytes.'));
  }

  const audioBuffer = await res.arrayBuffer();
  if (!audioBuffer || audioBuffer.byteLength === 0) {
    throw new Error('Fish Audio returned empty audio data.');
  }

  const audioBlob = new Blob([audioBuffer], { type: 'audio/mpeg' });
  const audioUrl = URL.createObjectURL(audioBlob);

  return {
    audioBlob,
    audioUrl,
    generationId,
  };
}
