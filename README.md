# Guolinguo

Aplicativo móvel de speaking e fluência por repetição guiada:

**escolher tema → ouvir → visualizar → compreender → repetir → avaliar → revisar**

O protótipo foi desenhado para brasileiros que já falam inglês e querem
melhorar ritmo, naturalidade e confiança. A IA cria uma prática sobre o tema
escolhido; ela não conduz conversa livre durante o exercício.

## Versão 0.3

- Tela inicial pergunta o tema da prática.
- Botão `+ Temas` abre a pesquisa sem sair da prática atual.
- Sugestões rápidas de tecnologia, viagens, vida social, trabalho e outros.
- Geração de 100 exercícios estruturados por IA em cinco blocos internos.
- Tela de carregamento dedicada enquanto o novo lote é preparado.
- Frase em inglês, tradução pt-BR, contexto e dica de fluência.
- Tradução sempre visível no lugar da transcrição fonética.
- Áudio reproduzido automaticamente uma única vez ao entrar em cada exercício.
- Botões de áudio normal e lento continuam disponíveis para repetição.
- Voz natural `marin` por IA, com áudio normal e lento.
- Seleção da melhor voz inglesa instalada no aparelho como contingência.
- Microfone, transcrição, avaliação local, repetição e revisão.
- Demonstração de hostel disponível quando o servidor ainda não foi ligado.

## Arquitetura segura

```text
Flutter no celular
    ├── POST /api/lessons  → textos estruturados
    └── POST /api/speech   → áudio MP3 natural
              │
              ▼
Servidor Guolinguo
    └── OpenAI API
```

A chave `OPENAI_API_KEY` existe apenas no servidor. Ela nunca deve ser incluída
no APK, no código Flutter ou em `--dart-define`.

Modelos padrão:

- Conteúdo: `gpt-5.6-sol`
- Voz: `gpt-4o-mini-tts`
- Voz escolhida: `marin`

O servidor permite alterar os modelos por variáveis de ambiente.
Ele também aplica um limite básico de solicitações. Antes de abrir o produto ao
público, adicione autenticação de usuários e limites por conta no provedor de
hospedagem.

## Executar o servidor

Requisitos: Node.js 20 ou superior e uma chave da OpenAI Platform.

```bash
cd server
cp .env.example .env
# Edite .env e preencha OPENAI_API_KEY
npm test
npm run dev
```

Verificação:

```bash
curl http://localhost:8787/health
```

Para o celular, publique o servidor com HTTPS. Não exponha a chave no
aplicativo.

## Executar o aplicativo

Requisitos:

- Flutter 3.44
- Dart 3
- Java 17
- Android SDK

```bash
flutter pub get
flutter analyze
flutter test
flutter run \
  --dart-define=GUOLINGUO_API_BASE_URL=https://seu-servidor.example
```

Para gerar o APK:

```bash
flutter build apk --debug \
  --dart-define=GUOLINGUO_API_BASE_URL=https://seu-servidor.example
```

Sem `GUOLINGUO_API_BASE_URL`, o aplicativo abre normalmente e oferece a
demonstração de hostel, mas a geração dinâmica por tema fica desabilitada.

No GitHub Actions, defina a variável de repositório
`GUOLINGUO_API_BASE_URL`; o workflow usará esse endereço no APK.

## Validação

```bash
flutter analyze
flutter test
npm test --prefix server
```

O workflow `Android APK` executa as validações e publica o artefato com versão
no nome, como `Guolinguo-v0.3-Poco-X7`.

## Estrutura

```text
lib/
├── core/theme/
└── features/practice/
    ├── data/
    ├── domain/
    ├── presentation/
    └── services/
server/
├── src/
└── test/
```

## Origem e licença

O bootstrap Flutter foi derivado de
[`j-j-gajjar/pronunciation_flutter_app`](https://github.com/j-j-gajjar/pronunciation_flutter_app).
Consulte [NOTICE.md](NOTICE.md) e [LICENSE](LICENSE).

O aplicativo informa ao usuário quando o áudio é uma voz gerada por IA.
