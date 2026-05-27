---
id: ESP-ID-001
titulo: Autenticação por passkey
tipo: comportamento
status: ativa
dono: gus
versao: 0.1.0
criada-em: 2026-05-27
ultima-revisao: 2026-05-27
relacionadas:
  - ESP-ARQ-003
  - DEC-0001
  - DEC-0002
substitui: null
substituida-por: null
artefatos:
  testes: testes/passkey.feature
  contrato: contratos/auth-api.openapi.yaml
  metricas: null
  runbook: null
---

# Autenticação por passkey

Especificação do sistema de autenticação do OCA ID usando passkey (FIDO2/WebAuthn) como método primário e passphrase BIP-39 como recovery.

## Comportamento

### Registro de conta

**Contexto:** Usuário visitante deseja criar uma conta OCA.

1. Usuário acessa a tela de registro
2. Sistema exibe formulário com:
   - Nome de exibição (obrigatório)
   - Confirmação de idade (obrigatório, ≥13 anos)
3. Usuário preenche e confirma
4. Sistema inicia cerimônia WebAuthn `create()`
   - `rp.name`: "OCA"
   - `rp.id`: `oca.id` (domínio do ID)
   - `user.name`: nome de exibição
   - `user.id`: UUID v7 gerado pelo servidor
   - `pubKeyCredParams`: ES256 (-7) e RS256 (-257)
   - `authenticatorSelection.residentKey`: "required"
   - `authenticatorSelection.userVerification`: "required"
   - `attestation`: "none"
5. Navegador solicita criação de passkey ao dispositivo
6. Usuário autentica localmente (biometria/PIN)
7. Dispositivo gera par de chaves; chave pública + attestation enviados ao servidor
8. Servidor valida e armazena credencial (id, publicKey, signCount=0, userId)
9. Servidor gera passphrase BIP-39 de 12 palavras:
   - `bip39.generateMnemonic(128)` → 12 palavras
   - Deriva seed: `bip39.mnemonicToSeed(mnemonic, "")`
   - Deriva chave HD: `hdkey.fromMasterSeed(seed)`
   - Deriva recovery key da chave HD
   - Armazena hash da recovery key no perfil do usuário
10. Servidor retorna passphrase ao cliente
11. Cliente exibe as 12 palavras com instrução clara:
    - "Guarde estas palavras em ordem. Sem elas, você perde o acesso permanentemente."
    - "A OCA não pode recuperar sua conta se você perder a passphrase."
    - "Não compartilhe. Não tire print."
12. Cliente exibe desafio de confirmação:
    - Mostra 4 palavras da passphrase em ordem aleatória
    - Usuário deve selecioná-las na ordem correta
13. Se confirmado, conta está criada; usuário é redirecionado à Casa

**Regras:**
- UUID v7 do usuário é imutável (id da conta)
- Uma conta = uma passkey ativa por vez
- A passphrase nunca é armazenada em plaintext pelo servidor
- O servidor armazena apenas dados necessários para validação WebAuthn + hash da recovery key

### Autenticação

**Contexto:** Usuário com conta existente deseja entrar.

1. Usuário acessa a tela de login
2. Sistema inicia cerimônia WebAuthn `get()`
   - `rpId`: `oca.id`
   - `userVerification`: "required"
   - `allowCredentials`: [] (vazio = qualquer passkey registrada no domínio)
3. Navegador solicita passkey ao dispositivo
4. Usuário autentica localmente (biometria/PIN)
5. Dispositivo assina desafio com chave privada
6. Servidor valida assinatura com chave pública armazenada
7. Servidor verifica e incrementa signCount
8. Servidor estabelece sessão (cookie httpOnly, secure, sameSite=strict)
9. Redireciona à Casa

**Regras:**
- Sessão expira em 7 dias com extensão por atividade
- Tentativas consecutivas: 5 falhas → bloqueio temporário de 15 min
- signCount previne replay de asserção

### Recovery

**Contexto:** Usuário perdeu acesso ao dispositivo com a passkey.

1. Usuário clica em "Perdeu o acesso?" na tela de login
2. Sistema solicita a passphrase de 12 palavras
3. Usuário insere as palavras na ordem correta
4. Servidor deriva recovery key da passphrase:
   - `bip39.mnemonicToSeed(phrase, "")`
   - `hdkey.fromMasterSeed(seed).derive("m/44'/0'/0'/0/0")`
   - Compara com hash armazenado
5. Se válido, inicia novo registro de passkey (mesmo fluxo do registro, sem gerar nova passphrase)
6. Credencial antiga é revogada (removida do servidor)
7. Nova credencial é armazenada
8. Usuário é autenticado

**Regras:**
- A passphrase NÃO é alterada no recovery (mantém as mesmas 12 palavras)
- Tentativas de recovery: 3 falhas → 1h de bloqueio
- Passphrase não pode ser verificada sem o desafio de recovery completo
- Recovery sempre revoga a passkey antiga e exige nova

### Revogação de passkey

**Contexto:** Usuário quer trocar de passkey sem usar a passphrase.

1. Usuário está autenticado
2. Acessa configurações de segurança
3. Clica em "Trocar passkey"
4. Sistema solicita passkey atual para confirmar identidade
5. Após confirmação, inicia novo registro
6. Credencial antiga é revogada
7. Nova credencial armazenada

## Contrato da API

### `POST /auth/register/begin`

Inicia cerimônia de registro WebAuthn.

**Request:**
```json
{
  "displayName": "string"
}
```

**Response (200):**
```json
{
  "challenge": "base64url",
  "rp": { "name": "OCA", "id": "oca.id" },
  "user": { "id": "base64url", "name": "string", "displayName": "string" },
  "pubKeyCredParams": [
    { "type": "public-key", "alg": -7 },
    { "type": "public-key", "alg": -257 }
  ],
  "authenticatorSelection": {
    "residentKey": "required",
    "userVerification": "required"
  },
  "attestation": "none",
  "timeout": 60000
}
```

### `POST /auth/register/complete`

Finaliza cerimônia de registro.

**Request:**
```json
{
  "userId": "base64url",
  "credential": {
    "id": "string",
    "rawId": "base64url",
    "response": {
      "clientDataJSON": "base64url",
      "attestationObject": "base64url"
    },
    "type": "public-key"
  }
}
```

**Response (201):**
```json
{
  "passphrase": ["word1", "word2", ..., "word12"],
  "challenge": {
    "words": ["word3", "word7", "word1", "word11"],
    "correctOrder": [2, 0, 3, 1]
  }
}
```

### `POST /auth/login/begin`

Inicia cerimônia de autenticação.

**Response (200):**
```json
{
  "challenge": "base64url",
  "rpId": "oca.id",
  "userVerification": "required",
  "timeout": 60000
}
```

### `POST /auth/login/complete`

Finaliza autenticação.

**Request:**
```json
{
  "credential": {
    "id": "string",
    "rawId": "base64url",
    "response": {
      "clientDataJSON": "base64url",
      "authenticatorData": "base64url",
      "signature": "base64url",
      "userHandle": "base64url"
    },
    "type": "public-key"
  }
}
```

**Response (200):**
```json
{
  "token": "string (JWT, httpOnly cookie)"
}
```

### `POST /auth/recover/begin`

Inicia recovery por passphrase.

**Request:**
```json
{
  "passphrase": ["word1", "word2", ..., "word12"]
}
```

**Response (200):**
```json
{
  "valid": true,
  "challenge": "base64url (WebAuthn registration challenge)"
}
```

**Response (401):**
```json
{
  "valid": false,
  "attemptsRemaining": 2
}
```

### `POST /auth/recover/complete`

Finaliza recovery com nova passkey.

**Request:**
```json
{
  "recoveryToken": "string",
  "credential": { ... }
}
```

**Response (200):**
```json
{
  "token": "string (JWT, httpOnly cookie)"
}
```

### `POST /auth/revoke`

Revoga passkey atual e registra nova.

**Request:** (autenticado)
```json
{
  "credential": { ... }
}
```

## Métricas (SLO)

| Métrica | Alvo | Janela |
|---------|------|--------|
| Latência p99 — register/begin | < 100ms | 5 min |
| Latência p99 — register/complete | < 500ms | 5 min |
| Latência p99 — login/begin | < 50ms | 5 min |
| Latência p99 — login/complete | < 500ms | 5 min |
| Disponibilidade | 99.9% | 30 dias |
| Taxa de erro de registro | < 1% | 1 dia |
| Taxa de erro de login | < 0.5% | 1 dia |
| Taxa de sucesso de recovery | > 95% | 30 dias |

## Cenários Gherkin

Ver `testes/passkey.feature` para cenários completos em pt-BR.
