# Guolinguo

**🇧🇷 Português** · [🇬🇧 English](#english)

Guolinguo é um app Android (Flutter) de **prática oral de idiomas**: você descreve uma situação do dia a dia, o app cria diálogos com IA, toca o áudio, você repete em voz alta e recebe uma avaliação do que falou. Versão atual: **0.4.6**.

<p align="center">
  <img src="docs/img/home.jpg" width="200" alt="Tela inicial">
  <img src="docs/img/practice.jpg" width="200" alt="Prática">
  <img src="docs/img/progress.jpg" width="200" alt="Progresso">
  <img src="docs/img/settings.jpg" width="200" alt="Ajustes">
</p>

## O que faz

- Diálogos gerados por IA para o contexto que você escolher (hostel, viagens, trabalho, negociação…).
- Fluxo de repetição guiada: ouvir → ver → entender → repetir → avaliar → revisar.
- Três velocidades de áudio: normal, devagar e palavra por palavra.
- Teste de nivelamento com gravação da sua voz.
- Reconhecimento de fala e avaliação de correspondência, completude e duração.
- Progresso local: pontos, sequência de dias, metas diárias.
- Interface e prática em 10 idiomas (pt, en, es, fr, de, it, ja, ko, zh, ar).
- Sem conta, sem anúncios, sem rastreamento: o progresso fica só no aparelho.

## Como funciona a IA

O app usa a API da [Groq](https://console.groq.com) com a **sua própria chave**, guardada no armazenamento seguro do aparelho. Veja [privacy-policy.md](privacy-policy.md). A pasta `server/` tem um proxy Node opcional (a chave fica no servidor, em `server/.env`, que não vai para o Git).

## Executar

Requisitos: Flutter estável, Dart 3, Java 17, Android SDK.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Build de release assinado: copie `android/key.properties.example` para `android/key.properties` e preencha (o arquivo é ignorado pelo Git). O workflow em `.github/workflows/android.yml` usa segredos do GitHub Actions.

## Feito com IA

Este projeto foi construído por uma pessoa com ajuda de assistentes de IA (Claude, Codex e Grok), coordenados por uma equipe de bots no Grok Bot. Todo código foi revisado e testado pelo autor.

## Autor

**Gustavo Bressan** · Bressan Labs · [@guhbressan2](https://x.com/guhbressan2) · [GitHub](https://github.com/guhbressan)

Licença [MIT](LICENSE). Origem do bootstrap Flutter em [NOTICE.md](NOTICE.md).

---

## English

Guolinguo is an Android (Flutter) app for **spoken language practice**. You describe a real-life situation, the app generates AI dialogues and plays the audio, you repeat out loud, and it scores what you said. Current version: **0.4.6**.

### Features

- AI-generated dialogues for any context you choose (hostel, travel, work, negotiation…).
- Guided repetition loop: listen → read → understand → repeat → evaluate → review.
- Three playback modes: normal, slow, and word by word.
- Placement test that records your voice.
- Speech recognition with scoring for match, completeness and duration.
- Local progress: points, streaks, daily goals.
- 10 languages (pt, en, es, fr, de, it, ja, ko, zh, ar).
- No account, no ads, no tracking: progress stays on your device.

### How the AI part works

The app calls the [Groq](https://console.groq.com) API with **your own key**, stored in the device's secure storage. See [privacy-policy.md](privacy-policy.md). The optional Node proxy in `server/` keeps the key server-side in `server/.env` (git-ignored).

### Run it

Requirements: Flutter (stable), Dart 3, Java 17, Android SDK.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

For signed release builds, copy `android/key.properties.example` to `android/key.properties` (git-ignored). CI is in `.github/workflows/android.yml` and reads signing secrets from GitHub Actions.

### Built with AI

Built by one person with AI coding assistants (Claude, Codex and Grok), orchestrated through a team of bots on Grok Bot. The author reviews and tests everything.

### Author

**Gustavo Bressan** · Bressan Labs · [@guhbressan2](https://x.com/guhbressan2) · [GitHub](https://github.com/guhbressan)

[MIT License](LICENSE). Flutter bootstrap origin: [NOTICE.md](NOTICE.md).
