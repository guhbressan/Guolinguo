# Guolinguo

Aplicativo móvel de speaking e fluência por repetição guiada:

**ouvir → visualizar → compreender → repetir → avaliar → revisar**

O primeiro protótipo foi desenhado para um usuário brasileiro que já fala
inglês e quer melhorar ritmo, naturalidade e confiança em situações reais.

## Primeiro módulo

- Inglês avançado
- Viagens e vida social
- Conhecendo pessoas em um hostel
- 10 frases naturais
- Tradução em português disponível, mas oculta por padrão
- Transcrição fonética e dica de ritmo
- Áudio normal e lento por TTS do aparelho
- Reconhecimento de fala em inglês
- Avaliação local de correspondência, completude e duração
- Repetição ilimitada, avanço livre e resumo de revisão

## Limites conhecidos do protótipo

A avaliação desta versão usa a transcrição produzida pelo reconhecedor nativo
do celular. Ela é útil para validar o fluxo e encontrar palavras omitidas, mas
não substitui uma análise fonética por fonema. A gravação e reprodução da
própria voz entrarão na próxima integração, junto com um avaliador de áudio
capaz de receber o arquivo gravado.

## Executar

Requisitos:

- Flutter 3.44
- Dart 3
- Java 17
- Android SDK

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Para gerar um APK de teste:

```bash
flutter build apk --debug
```

O arquivo será criado em:

`build/app/outputs/flutter-apk/app-debug.apk`

## Estrutura

```text
lib/
├── core/theme/
└── features/practice/
    ├── data/          # conteúdo da primeira trilha
    ├── domain/        # exercício e resultado
    ├── presentation/  # prática e resumo
    └── services/      # áudio, reconhecimento e avaliação
```

## CI

O workflow `Android APK` executa análise estática, testes e build do APK. O
artefato gerado se chama `guolinguo-poco-x7-debug`.

## Origem e licença

O bootstrap Flutter foi derivado de
[`j-j-gajjar/pronunciation_flutter_app`](https://github.com/j-j-gajjar/pronunciation_flutter_app).
Consulte [NOTICE.md](NOTICE.md) e [LICENSE](LICENSE).
