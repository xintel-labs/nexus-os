# Wyoming Protocol

A peer-to-peer TCP protocol for voice assistants (basically JSONL + PCM audio)

Used in Home Assistant for communication with voice services.

ref: [Wyoming Protocol](https://github.com/OHF-Voice/wyoming.git) (AI Voice Pipeline)

## Why Home Assistant Prefers Wyoming over an OpenAI API for Local Models

Even if your local container hosted an OpenAI-compatible API endpoint
(like `/v1/audio/transcriptions`), Home Assistant would have to constantly open HTTP connections, dump complete audio files, and parse JSON responses.

Using Wyoming gives you:

- **Lower Latency:** Because it streams over a persistent TCP socket using lightweight binary protocol
  events, there's zero HTTP header overhead.

- **Native Integration:** Home Assistant's _Assist_ pipeline was architected
  natively around Wyoming. Satellites (like ESPHome voice assistants) stream
  audio straight to Wyoming servers without needing an intermediate transcoding step.

## Wyoming Projects (Officially Supported models)

Other models might work too, but they are not officially supported.

- Audio input/output
    - [mic-external](https://github.com/rhasspy/wyoming-mic-external)
        - [snd-external](https://github.com/rhasspy/wyoming-snd-external)
        - [SDL2](https://github.com/rhasspy/wyoming-sdl2)
- Wake word detection
    - [openWakeWord](https://github.com/rhasspy/wyoming-openwakeword)
        - [porcupine1](https://github.com/rhasspy/wyoming-porcupine1)
        - [snowboy](https://github.com/rhasspy/wyoming-snowboy)
        - [microWakeWord](https://github.com/rhasspy/wyoming-microwakeword)
- Speech-to-text
    - [Faster Whisper](https://github.com/rhasspy/wyoming-faster-whisper)
        - [Vosk](https://github.com/rhasspy/wyoming-vosk)
        - [Whisper.cpp](https://github.com/rhasspy/wyoming-whisper-cpp)
- Text-to-speech
    - [Piper](https://github.com/rhasspy/wyoming-piper)
- Intent handling
    - [handle-external](https://github.com/rhasspy/wyoming-handle-external)


### OpenWakeWord

OpenWakeWord is a lightweight open-source wake word detection model that can be used to detect specific wake words in audio streams.

What other models are built-in?

Apart from ok_nabu, the standard rhasspy/wyoming-openwakeword container includes other default open-source models out of the box, such as:

- hey_jarvis
- alexa
- hey_mycroft
- jarvis

## Work in Progress

The Wyoming protocol implementation is currently a work in progress.
The most recent version you find in the [NEXUS-OS dev_wyoming branch](https://github.com/xintel-labs/nexus-os/tree/dev_wyoming) repository.

## Acknowledgments

To get wyoming compatible API's in to NEXUS-OS we use the libraries from:

- Wyoming for RK3576 [Github repo of Hanzo-Huang](https://github.com/Hanzo-Huang/rk3576-home-assistant-voice.git)
- [Wyoming Protocol](https://github.com/OHF-Voice/wyoming.git) (AI Voice Pipeline)
