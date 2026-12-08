// Phone camera capture modal supporting live Photo/Video capture with native camera input fallback [Commented by: Google AI Studio on 07/12/2026 16:19]

import React, { useCallback, useEffect, useRef, useState } from 'react';

interface MobileCameraModalProps {
  isOpen: boolean;
  theme: 'Neon Black' | 'Minimalist Light';
  onClose: () => void;
  onCaptureFile: (file: File) => void;
  onFallbackSystemCamera: (captureKind?: 'photo' | 'video') => void;
}

export const MobileCameraModal: React.FC<MobileCameraModalProps> = ({
  isOpen,
  theme,
  onClose,
  onCaptureFile,
  onFallbackSystemCamera,
}) => {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const mediaRecorderRef = useRef<MediaRecorder | null>(null);
  const recordedChunksRef = useRef<Blob[]>([]);
  const timerIntervalRef = useRef<number | null>(null);

  const [captureKind, setCaptureKind] = useState<'photo' | 'video'>('photo');
  const [facingMode, setFacingMode] = useState<'environment' | 'user'>('environment');
  const [isStarting, setIsStarting] = useState(false);
  const [isRecording, setIsRecording] = useState(false);
  const [recordingSeconds, setRecordingSeconds] = useState(0);
  const [cameraError, setCameraError] = useState<string | null>(null);

  const stopCameraResources = useCallback(() => {
    if (timerIntervalRef.current !== null) {
      window.clearInterval(timerIntervalRef.current);
      timerIntervalRef.current = null;
    }
    if (mediaRecorderRef.current && mediaRecorderRef.current.state !== 'inactive') {
      try {
        mediaRecorderRef.current.stop();
      } catch {}
    }
    mediaRecorderRef.current = null;
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((track) => track.stop());
      streamRef.current = null;
    }
    if (videoRef.current) {
      videoRef.current.srcObject = null;
    }
    setIsRecording(false);
    setRecordingSeconds(0);
  }, []);

  const startCameraStream = useCallback(
    async (targetFacing: 'environment' | 'user', targetKind: 'photo' | 'video') => {
      stopCameraResources();
      setCameraError(null);

      if (typeof navigator === 'undefined' || !navigator.mediaDevices?.getUserMedia) {
        setCameraError('Live browser camera is unavailable here. Use your phone camera app below.');
        return;
      }

      setIsStarting(true);
      try {
        let stream: MediaStream;
        try {
          stream = await navigator.mediaDevices.getUserMedia({
            video: { facingMode: { ideal: targetFacing } },
            audio: targetKind === 'video',
          });
        } catch {
          // Retry video-only stream if microphone access is declined for video mode [Commented by: Google AI Studio on 07/12/2026 16:19]
          stream = await navigator.mediaDevices.getUserMedia({
            video: { facingMode: { ideal: targetFacing } },
            audio: false,
          });
        }

        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          await videoRef.current.play().catch(() => {});
        }
      } catch (err: unknown) {
        const errorName = err instanceof Error ? err.name : 'CameraError';
        if (errorName === 'NotAllowedError' || errorName === 'PermissionDeniedError') {
          setCameraError('Camera permission denied. Allow camera access or open your phone camera app below.');
        } else {
          setCameraError('Could not start live camera preview. Open your phone camera app below.');
        }
      } finally {
        setIsStarting(false);
      }
    },
    [stopCameraResources]
  );

  useEffect(() => {
    if (!isOpen) {
      stopCameraResources();
      setCameraError(null);
      return;
    }
    void startCameraStream(facingMode, captureKind);
    return () => {
      stopCameraResources();
    };
  }, [isOpen, facingMode, captureKind, startCameraStream, stopCameraResources]);

  if (!isOpen) return null;

  const handleTakePhoto = () => {
    const videoEl = videoRef.current;
    if (!videoEl || videoEl.videoWidth === 0 || videoEl.videoHeight === 0) {
      setCameraError('Camera frame is not ready yet. Please try again.');
      return;
    }
    const canvas = document.createElement('canvas');
    canvas.width = videoEl.videoWidth;
    canvas.height = videoEl.videoHeight;
    const ctx = canvas.getContext('2d');
    if (!ctx) {
      setCameraError('Unable to capture image frame.');
      return;
    }
    ctx.drawImage(videoEl, 0, 0, canvas.width, canvas.height);
    canvas.toBlob(
      (blob) => {
        if (!blob) {
          setCameraError('Failed to save captured photo.');
          return;
        }
        const file = new File([blob], `camera-photo-${Date.now()}.jpg`, {
          type: 'image/jpeg',
          lastModified: Date.now(),
        });
        stopCameraResources();
        onCaptureFile(file);
        onClose();
      },
      'image/jpeg',
      0.92
    );
  };

  const handleToggleVideoRecording = () => {
    if (isRecording) {
      if (mediaRecorderRef.current && mediaRecorderRef.current.state !== 'inactive') {
        mediaRecorderRef.current.stop();
      }
      return;
    }

    const stream = streamRef.current;
    if (!stream || typeof MediaRecorder === 'undefined') {
      onClose();
      onFallbackSystemCamera('video');
      return;
    }

    const mimeCandidates = [
      'video/mp4',
      'video/webm;codecs=vp9,opus',
      'video/webm;codecs=vp8,opus',
      'video/webm',
    ];
    const chosenMime = mimeCandidates.find((m) => MediaRecorder.isTypeSupported(m)) || '';
    recordedChunksRef.current = [];

    try {
      const recorder = chosenMime
        ? new MediaRecorder(stream, { mimeType: chosenMime })
        : new MediaRecorder(stream);

      recorder.ondataavailable = (ev: BlobEvent) => {
        if (ev.data && ev.data.size > 0) {
          recordedChunksRef.current.push(ev.data);
        }
      };

      recorder.onstop = () => {
        if (timerIntervalRef.current !== null) {
          window.clearInterval(timerIntervalRef.current);
          timerIntervalRef.current = null;
        }
        setIsRecording(false);
        setRecordingSeconds(0);
        const finalType = recorder.mimeType || chosenMime || 'video/webm';
        const ext = finalType.includes('mp4') ? 'mp4' : 'webm';
        const videoBlob = new Blob(recordedChunksRef.current, { type: finalType });
        recordedChunksRef.current = [];
        if (videoBlob.size > 0) {
          const file = new File([videoBlob], `camera-video-${Date.now()}.${ext}`, {
            type: finalType,
            lastModified: Date.now(),
          });
          stopCameraResources();
          onCaptureFile(file);
          onClose();
        }
      };

      mediaRecorderRef.current = recorder;
      recorder.start(250);
      setIsRecording(true);
      setRecordingSeconds(0);
      timerIntervalRef.current = window.setInterval(() => {
        setRecordingSeconds((prev) => prev + 1);
      }, 1000);
    } catch {
      onClose();
      onFallbackSystemCamera('video');
    }
  };

  const formatDuration = (secs: number) => {
    const mins = Math.floor(secs / 60);
    const rem = secs % 60;
    return `${String(mins).padStart(2, '0')}:${String(rem).padStart(2, '0')}`;
  };

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="mobile-camera-modal-title"
      className="fixed inset-0 z-[70] flex items-center justify-center bg-black/90 backdrop-blur-sm p-3"
    >
      <div
        className={`w-full max-w-md rounded-2xl overflow-hidden border shadow-2xl flex flex-col ${
          theme === 'Minimalist Light'
            ? 'bg-white border-neutral-300 text-neutral-900'
            : 'bg-[#101010] border-[#2e2e2e] text-white'
        }`}
      >
        <div className="flex items-center justify-between px-4 py-3 border-b border-inherit">
          <div className="flex items-center gap-2">
            <h3 id="mobile-camera-modal-title" className="text-sm font-bold">
              Use Camera
            </h3>
            {isRecording && (
              <span className="px-2 py-0.5 rounded bg-red-600 text-white text-[10px] font-mono font-bold animate-pulse">
                REC {formatDuration(recordingSeconds)}
              </span>
            )}
          </div>
          <button
            type="button"
            onClick={() => {
              stopCameraResources();
              onClose();
            }}
            aria-label="Close camera"
            className="text-neutral-400 hover:text-white text-sm font-bold cursor-pointer px-1"
          >
            ✕
          </button>
        </div>

        <div className="relative w-full aspect-[3/4] max-h-[58vh] bg-black flex items-center justify-center overflow-hidden">
          <video
            ref={videoRef}
            playsInline
            muted
            autoPlay
            className="w-full h-full object-cover"
          />

          {isStarting && (
            <div className="absolute inset-0 flex items-center justify-center bg-black/60 text-white text-xs">
              Starting phone camera...
            </div>
          )}

          {cameraError && (
            <div className="absolute inset-0 flex flex-col items-center justify-center bg-black/85 text-center p-5 gap-3">
              <p className="text-xs text-neutral-200 leading-relaxed">{cameraError}</p>
              <div className="flex flex-wrap items-center justify-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    stopCameraResources();
                    onFallbackSystemCamera('photo');
                    onClose();
                  }}
                  className="px-3.5 py-2 rounded-xl accent-btn text-xs font-semibold cursor-pointer"
                >
                  Open Photo Camera
                </button>
                <button
                  type="button"
                  onClick={() => {
                    stopCameraResources();
                    onFallbackSystemCamera('video');
                    onClose();
                  }}
                  className="px-3.5 py-2 rounded-xl bg-[#1f1f1f] border border-[#3a3a3a] text-white text-xs font-semibold cursor-pointer"
                >
                  Open Video Camera
                </button>
              </div>
            </div>
          )}
        </div>

        <div className="p-4 flex flex-col gap-3">
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-1.5">
              <button
                type="button"
                disabled={isRecording}
                onClick={() => setCaptureKind('photo')}
                className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${
                  captureKind === 'photo'
                    ? 'accent-btn'
                    : theme === 'Minimalist Light'
                    ? 'bg-neutral-100 text-neutral-700'
                    : 'bg-[#1a1a1a] text-neutral-300'
                }`}
              >
                Photo
              </button>
              <button
                type="button"
                disabled={isRecording}
                onClick={() => setCaptureKind('video')}
                className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors cursor-pointer ${
                  captureKind === 'video'
                    ? 'accent-btn'
                    : theme === 'Minimalist Light'
                    ? 'bg-neutral-100 text-neutral-700'
                    : 'bg-[#1a1a1a] text-neutral-300'
                }`}
              >
                Video
              </button>
            </div>

            <button
              type="button"
              disabled={isRecording}
              onClick={() => setFacingMode((prev) => (prev === 'environment' ? 'user' : 'environment'))}
              className={`px-3 py-1.5 rounded-lg text-xs font-medium border transition-colors cursor-pointer ${
                theme === 'Minimalist Light'
                  ? 'border-neutral-300 text-neutral-700 hover:bg-neutral-100'
                  : 'border-[#333] text-neutral-300 hover:bg-[#1a1a1a]'
              }`}
            >
              Flip Camera
            </button>
          </div>

          <div className="flex items-center justify-between gap-2">
            <button
              type="button"
              disabled={isRecording}
              onClick={() => {
                stopCameraResources();
                onFallbackSystemCamera(captureKind);
                onClose();
              }}
              className={`px-3 py-2 rounded-xl text-xs font-medium border cursor-pointer ${
                theme === 'Minimalist Light'
                  ? 'border-neutral-300 text-neutral-700 hover:bg-neutral-100'
                  : 'border-[#333] text-neutral-300 hover:bg-[#1a1a1a]'
              }`}
            >
              System Camera
            </button>

            {captureKind === 'photo' ? (
              <button
                type="button"
                onClick={handleTakePhoto}
                disabled={Boolean(cameraError) || isStarting}
                className="flex-1 py-2.5 rounded-xl accent-btn text-xs font-bold cursor-pointer disabled:opacity-50"
              >
                Take Photo &amp; Upload
              </button>
            ) : (
              <button
                type="button"
                onClick={handleToggleVideoRecording}
                disabled={Boolean(cameraError) || isStarting}
                className={`flex-1 py-2.5 rounded-xl text-xs font-bold cursor-pointer disabled:opacity-50 ${
                  isRecording
                    ? 'bg-red-600 hover:bg-red-700 text-white'
                    : 'accent-btn'
                }`}
              >
                {isRecording ? 'Stop Recording & Upload' : 'Start Video Recording'}
              </button>
            )}
          </div>
        </div>
      </div>
    </div>
  );
};
