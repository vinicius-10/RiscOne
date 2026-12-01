# Modelo Latex para desenvolvimento de TCCs da UTFPR

  **Histórico:** a primeira versão foi criada pelo DACOM, no campus Campo Mourão. Depois, o modelo foi editado por professores do campus Cornélio Procópio, entre eles o Prof. Dr. Cristiano Marcos Agulhari.

  Este modelo LaTeX permite a produção de trabalhos acadêmicos (teses, dissertações, trabalhos de conclusão, etc.) da Universidade Tecnológica Federal do Paraná (UTFPR).

# >> Atenção - Leia isso antes de usar esse template<< 

**Compatibilidade:** em novembro de 2026, a configuração padrão foi compilada sem erros com pdfLaTeX no **TeX Live 2026** (Overleaf da UTFPR) e no **TeX Live 2021**. No Overleaf, escolha o compilador pdfLaTeX. Se aparecer um erro de arquivos antigos, limpe os arquivos em cache e compile de novo.

Esse template foi **desenvolvido por professores**,  com a intenção de ajudar os alunos com as entregas na biblioteca. Não há uma equipe especializada e dedicada mantendo tal template, mas sim professores trabalhando além das suas funções básicas, que são: ensino, pesquisa e extensão.

Também os mantenedores deste template não são especializados em LaTeX, muito menos em normas da ABNT. Todos que contribuíram com o template fizeram isso visando deixá-lo o mais próximo possível das normas da ABNT e das regras, anseios e expectativas da biblioteca da UTFPR. É muito importante entender que os desenvolvedores do template não têm relação direta com a biblioteca ou com a ABNT. Ou seja, **não são os desenvolvedores do template que ditam as regras e normas dos textos que devem ser entregues à biblioteca**.

É válido informar também, que como **não há uma equipe dedicada e especializada, o tempo para colaborar com o template é curto**. Desta forma, pode ser que não sejam empregadas as melhores técnicas, métodos e ferramentas para o desenvolvimento do template. Também pode acontecer do template não atender completamente todos os anseios e exigências da ABNT e da biblioteca, pois por exemplo, muitas regras de redação possuem questões interpretativas. Assim, o template sempre estará em contínua evolução e seria extremamente interessante que as pessoas (alunos,  professores,  técnicos e entusiastas) colaborarem com a evolução do template. **Toda ajuda será bem vinda!** Isso pode ser feito enviando e-mail para os desenvolvedores, desta forma, assim que possível esses vão tentar melhorar o template.

O template é apenas mais uma ferramenta para o desenvolvimento de trabalhos para a biblioteca. Todavia, podem existir outros templates LaTeX. Assim como há templates em outros formatos, que não o LaTeX. O mais importante é que qualquer pessoa, utilizando a princípio qualquer ferramenta, pode desenvolver textos que atendem os requisitos da biblioteca apenas estudando, interpretando e seguindo as regras da UTFPR e da ABNT, que estão disponíveis na página Web da instituição. **O template é só um facilitador**.

Por fim,  é necessário entender que infelizmente o ambiente LaTeX pode ser complexo e gerar resultados distintos dependendo do: sistema operacional,  pacotes LaTeX utilizados,  configurações alteradas, editor utilizado, a forma que está sendo redigida textos, figuras,  etc. Assim não há como garantir que o resultado final será o esperado.  Dito tudo isso,  **>>UTILIZE ESSE TEMPLATE POR SUA CONTA E RISCO<<. Os desenvolvedores e colaboradores deste template não se responsabilizam pelo resultado do uso deste template e se eximem de qualquer responsabilidade.**

Este modelo usa como referência as normas ABNT adotadas pela UTFPR, conforme a página [Trabalhos acadêmicos](https://www.utfpr.edu.br/bibliotecas/trabalhos-academicos) (lista conferida em 21 de novembro de 2026). Confira sempre as edições em vigor:

-   **ABNT NBR 6023:2018**: Referências
-   **ABNT NBR 6024:2012**: Numeração progressiva das seções de um documento
-   **ABNT NBR 6027:2012**: Sumário
-   **ABNT NBR 6028:2021**: Resumo, resenha e recensão
-   **ABNT NBR 6034:2004**: Índice
-   **ABNT NBR 10520:2023**: Citações em documentos
-   **ABNT NBR 14724:2024**: Trabalhos acadêmicos
-   **ABNT NBR 15287:2025**: Projeto de pesquisa

### Dicas para iniciar o desenvolvimento do trabalho
  
-  Para iniciantes em LaTeX o github do abntex2 possui um excelente tutorial com diversos links: [Por Onde Começar?](https://github.com/abntex/abntex2/wiki/PorOndeComecar).
- Ainda no github do abntex2 existe uma lista com diversas ferramentas que podem ser utilizadas para desenvolver o seu trabalho: [Ferramentas](https://github.com/abntex/abntex2/wiki/Ferramentas).

## Créditos

- **Autor e mantenedor original:** Vinicius Pegorini (vinicius@utfpr.edu.br)
- **Criação e atualizações (DACOM):** Marco Aurélio Graciotto Silva, Rogério Aparecido Gonçalves e Luiz Arthur Feitosa dos Santos
- **Edição posterior:** Prof. Dr. Cristiano Marcos Agulhari
- **Versão 2.6 (abril de 2025):** Silvio Sanches, a pedido da biblioteca da UTFPR
- **Esta versão (novembro de 2026):** Vinicius Souza Dias, com ajustes para o TeX Live 2026, correções e limpeza. As mudanças estão no Registro, no fim deste arquivo.

## Licença

Os avisos abaixo estavam nos arquivos do template e foram reunidos aqui.

**`utfpr.cls`, `main.tex` e `variaveis.tex`:**

Copyright (C) 2020 Vinicius Pegorini (vinicius@utfpr.edu.br)

This work may be distributed and/or modified under the conditions of the LaTeX Project Public License, either version 1.3 of this license or (at your option) any later version. The latest version of this license is in <http://www.latex-project.org/lppl.txt> and version 1.3 or later is part of all distributions of LaTeX version 2005/12/01 or later.

This work has the LPPL maintenance status `maintained'. The Current Maintainer of this work is Vinicius Pegorini.

This work consists of the files utfpr.cls, main.tex, and variaveis.tex.

**Aviso que também constava em `variaveis.tex`:** o template utiliza a licença [CC BY](https://creativecommons.org/licenses/by/4.0/deed.pt_BR). Esta licença permite que outros distribuam, remixem, adaptem e criem a partir deste trabalho, mesmo para fins comerciais, desde que atribuam o devido crédito pela criação original.

O arquivo `abntex2-alf.bst` mantém a licença e os créditos próprios no início do arquivo.

## Referências
Foi desenvolvido baseado no modelo de trabalhos acadêmicos do abnTeX2, disponível em <http://www.abntex.net.br/>, que atende aos requisitos das normas da Associação Brasileira de Normas Técnicas (ABNT) para produção de documentos técnicos e científicos brasileiros, bem como em diversos trechos de códigos desenvolvidos por usuários do TeX-LaTeX Stack Exchange, disponível em <http://tex.stackexchange.com/>.

Foi desenvolvido baseado nos modelos:

- utfprpgtex.cls, desenvolvido por Luiz E. M. Lima, luizeduardomlima@gmail.com.
- Monografia-utfpr-dagro-nov2019.cls, desenvolvido por Jorge Jamhour, jamhour@utfpr.edu.br.

Estado: adicionado por Vinicius Pegorini e Luiz Arthur Feitosa dos Santos (luizsantos@utfpr.edu.br), manutenção sob demanda.

Última atualização: 30 de Abril de 2025 (Versão 3.0) - Silvio Sanches

---
It was developed based on the abnTeX2 academic works template, available at <http://www.abntex.net.br/>, which meets the standards requirements of the Brazilian Association of Technical Standards (ABNT) for development of technical and scientific Brazilian documents, as well as several code snippets developed by TeX-LaTeX Stack Exchange users, available at <http://tex.stackexchange.com/>.

It was developed based on:
 - utfprpgtex.cls academic works template, developed by Luiz E. M. Lima,
   luizeduardomlima@gmail.com. 
  - Monografia-utfpr-dagro-nov2019.cls
   academic works template, , developed by prof. Jorge Jamhour.

Status: added by Vinicius Pegorini, maintenance on demand.

Last updated: Ago 10, 2022 (Version 2.5), by Luiz Arthur Feitosa dos Santos (luizsantos@utfpr.edu.br).

Last updated: Ago 30, 2025 (Version 3.0), by Silvio Sanches

Registro:

* Na versão 2.4 foi adicionado a capacidade de compilar nativamente para PDF/A, variando de PDF/A-1b, PDF/A-2b e PDF/A-3b. Ver capítulo de exemplos para entender mais a respeito do PDF/A, como compilar, seus problemas e soluções. 

* A versão 2.4a foi removido os warnings e comandos que aparentemente não estavam sendo necessários para a criação do PDF/A.

* A versão 2.4b foi alterado o "In:", nas referências para ficar em itálico. 

* A versão 2.4c foi adicionada as lista de figura, tabela, etc em negrito.

* A versão 2.5 foi configurada para não contar a capa e folha de rosto, também a fonte referente ao número da página foi alterada para tamanho 10. Para isso foram alterados os arquivos main.tex e utfpr.cls.

* A versão 2.5a adiciona apenas o texto que exime os desenvolvedores deste template de qualquer responsabilidade a respeito do trabalho de quem utilizar tal template.

* A versão 2.6 foi disponibilizada em abril de 2025

* Em novembro de 2026, Vinicius Souza Dias ajustou o modelo para o TeX Live 2026, corrigiu erros e limpou o código. Os arquivos alterados foram `utfpr.cls`, `main.tex`, `variaveis.tex`, `configuracoes.tex`, `abntex2-alf.bst`, `main.bib`, este readme e os textos de exemplo em `capitulos`, `PreTexto` e `PosTexto`. Os dados de `variaveis.tex` foram reorganizados: ao atualizar um trabalho antigo, troque `utfpr.cls` e `variaveis.tex` juntos e preencha os dados novamente. A margem inferior (2 cm) e o recuo do parágrafo (1,5 cm) também foram corrigidos, o que pode mudar a quebra de páginas. Os códigos-fonte passaram a usar a fonte Latin Modern Mono em tamanho 10, espaço simples, moldura e cores por categoria, com quatro exemplos em `capitulos/cap-desenvolvimento.tex` e uma lista própria. A lista de siglas passou a ter espaço simples e definições alinhadas: em `PreTexto/lista-acronimos.tex`, informe entre colchetes a sigla mais longa.