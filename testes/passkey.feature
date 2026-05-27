# language: pt

Funcionalidade: Autenticação por passkey
  Como usuário da OCA
  Quero criar e acessar minha conta usando passkey
  Para ter uma experiência segura e sem senha

  Contexto:
    Dado que estou na página de login da OCA

  # --- Registro ---

  Cenário: Registro com sucesso
    Quando solicito criar uma nova conta
    E informo meu nome de exibição "Gus"
    E confirmo que tenho 13 anos ou mais
    Então o sistema inicia o registro de passkey
    E eu autentico com biometria no meu dispositivo
    Então recebo uma passphrase de 12 palavras
    E confirmo a passphrase na ordem correta
    E sou redirecionado para a OCA Casa

  Cenário: Registro sem biometria disponível
    Quando solicito criar uma nova conta
    E meu dispositivo não suporta biometria
    Então o registro falha com "Dispositivo não compatível"
    E uma mensagem explica que passkey requer biometria ou PIN

  Cenário: Registro com confirmação de passphrase incorreta
    Quando confirmo a passphrase na ordem errada
    Então recebo "Ordem incorreta. Tente novamente."
    E posso tentar novamente

  Cenário: Registro com idade insuficiente
    Quando informo que tenho menos de 13 anos
    Então o registro é bloqueado
    E uma mensagem explica o requisito de idade

  # --- Autenticação ---

  Cenário: Login com sucesso
    Dado que tenho uma conta registrada
    Quando solicito entrar
    E autentico com minha passkey
    Então sou autenticado e redirecionado para a Casa

  Cenário: Login com múltiplas passkeys no dispositivo
    Dado que tenho mais de uma passkey registrada para "oca.id"
    Quando solicito entrar
    Então posso selecionar qual passkey usar
    E após selecionar e autenticar, entro na conta correspondente

  Cenário: Bloqueio após falhas consecutivas
    Quando falho a autenticação 5 vezes
    Então a conta é bloqueada temporariamente por 15 minutos
    E recebo "Muitas tentativas. Tente novamente em 15 minutos."

  # --- Recovery ---

  Cenário: Recovery com passphrase correta
    Dado que perdi acesso ao dispositivo com minha passkey
    Quando clico em "Perdeu o acesso?"
    E insiro minha passphrase de 12 palavras na ordem correta
    Então o sistema inicia um novo registro de passkey
    E após registrar, entro na minha conta
    E minha passkey antiga é revogada

  Cenário: Bloqueio de recovery após falhas
    Quando insiro a passphrase incorreta 3 vezes
    Então o recovery é bloqueado por 1 hora
    E recebo "Muitas tentativas. Tente novamente em 1 hora."

  Cenário: Passphrase comprometida não afeta sem recovery
    Dado que alguém descobriu minha passphrase
    Mas eu ainda tenho acesso à minha passkey
    Quando a pessoa tenta recovery com a passphrase
    Então eu sou notificado por email que um recovery foi iniciado
    E posso cancelar o recovery na minha conta

  # --- Revogação ---

  Cenário: Troca de passkey por vontade própria
    Dado que estou autenticado
    Quando acesso configurações de segurança
    E solicito trocar minha passkey
    E confirmo com minha passkey atual
    Então uma nova passkey é registrada
    E a anterior é revogada

  # --- Sessão ---

  Cenário: Sessão expira após inatividade
    Dado que estou autenticado
    Quando fico inativo por 7 dias
    Então minha sessão expira
    E preciso autenticar novamente

  Cenário: Sessão é estendida por atividade
    Dado que estou autenticado
    Quando uso a OCA ativamente
    Então minha sessão não expira
