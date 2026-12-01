%%%% Classe para trabalhos acadêmicos da UTFPR
%% Copyright (C) 2020 Vinicius Pegorini. Modificada; créditos, avisos e mudanças: readme.md
%% Licença: LPPL 1.3 ou posterior (http://www.latex-project.org/lppl.txt)

%% Identificação
\NeedsTeXFormat{LaTeX2e}[2005/12/01]
\ProvidesClass{utfpr}[2021/10/28 v2.0]

\RequirePackage{setspace}



%% Classe e opções
\RequirePackage{color}%% Controle de cores em documentos LaTeX
\RequirePackage{substr}%% Controle de substrings em strings
\DeclareOption*{\PassOptionsToClass{\CurrentOption}{abntex2}}%% Envio das opções atuais para a classe abntex2
%% -- Opções da classe utfpr
%%    -- Impressão dos elementos pré-textuais
\newif\if@pretexttwoside%% Condicional para impressão dos elementos pré-textuais
\DeclareOption{pretextualoneside}{\typeout{-----> Option: pretextualoneside}\@pretexttwosidefalse}%% Anverso
\DeclareOption{pretextualtwoside}{\typeout{-----> Option: pretextualtwoside}\@pretexttwosidetrue}%% Anverso e verso
%%    -- Fonte do texto
\DeclareOption{fontetimes}{\typeout{-----> Option: fontetimes}\gdef\@tipodefonte{\rmdefault}}%% Times
\DeclareOption{fontearial}{\typeout{-----> Option: fontearial}\gdef\@tipodefonte{\sfdefault}}%% Arial
\DeclareOption{fontecourier}{\typeout{-----> Option: fontecourier}\gdef\@tipodefonte{\ttdefault}}%% Courier
%%    -- Cores nos vínculos (padrões: citecolor = green, filecolor = cyan, linkcolor = red, urlcolor = magenta)
\definecolor{bblue}{rgb}{0, 0, 0.25}%% Azul-escuro
\definecolor{gray}{rgb}{0.5, 0.5, 0.5}%% Cinza
\def\@cordosvinculos{black}%% Preto
\DeclareOption{vinculoscoloridos}{\typeout{-----> Option: vinculoscoloridos}\def\@cordosvinculos{bblue}}%% Azul escuro
\def\@citecolor{\@cordosvinculos}%% Cor das citações
\def\@filecolor{\@cordosvinculos}%% Cor dos arquivos
\def\@linkcolor{\@cordosvinculos}%% Cor dos links
\def\@urlcolor{\@cordosvinculos}%% Cor das urls

%%    -- Remoção do recuo dos itens no sumário
\newif\if@semrecuonosumario%% Condicional para remoção do recuo dos itens no sumário
\@semrecuonosumariofalse%% Padrão
\DeclareOption{semrecuonosumario}{\typeout{-----> Option: semrecuonosumario}\@semrecuonosumariotrue}%% Remove o recuo
%%    -- Compilação de glossários e índices utilizando makeindex
\newif\if@usemakeindex%% Condicional para compilação de glossários e índices utilizando makeindex
\@usemakeindexfalse%% Desabilita
\DeclareOption{usemakeindex}{\typeout{-----> Option: usemakeindex}\@usemakeindextrue}%% Habilita
%%    -- Alinhamento das legendas
\newif\if@legendascentralizadas%% Condicional para o alinhamento das legendas
\@legendascentralizadastrue%% Centralizado (padrão)
\DeclareOption{legendascentralizadas}{\typeout{-----> Option: legendascentralizadas}\@legendascentralizadastrue}%% Centralizado
%%    -- Folha de aprovação do programa de pós-graduação
\newif\if@aprovacaoestiloppg%% Condicional para a folha de aprovação do programa de pós-graduação
\@aprovacaoestiloppgfalse%% Estilo padrão
\DeclareOption{aprovacaoestiloppg}{\typeout{-----> Option: aprovacaoestiloppg}\@aprovacaoestiloppgtrue}%% Estilo do PPG
%%    -- Assinaturas na folha de aprovação
\newif\if@pardeassinaturas%% Condicional para as assinaturas na folha de aprovação
\@pardeassinaturasfalse%% Em uma única coluna
\DeclareOption{pardeassinaturas}{\typeout{-----> Option: pardeassinaturas}\@pardeassinaturastrue}%% Em até duas colunas
%%    -- Linhas de assinaturas na folha de aprovação
\newif\if@linhasdeassinaturas%% Condicional para as linhas de assinaturas na folha de aprovação
\@linhasdeassinaturasfalse%% Remove as linhas
\DeclareOption{linhasdeassinaturas}{\typeout{-----> Option: linhasdeassinaturas}\@linhasdeassinaturastrue}%% Adiciona as linhas
\ProcessOptions\relax%% Processamento das opções
%% O memoir 3.8.5 removeu \settocpreprocessor, mas o abnTeX2 ainda precisa dele para o
%% sumário da NBR 6027 (sem ele, usa o tradicional). O gancho interno continua no memoir.
\newcommand\utfpr@settocpreprocessor[2]{\@namedef{#1@f@rtoc@before@write@hook}{#2}}
\AddToHook{class/memoir/after}{%
  \ifdefined\settocpreprocessor\else\let\settocpreprocessor\utfpr@settocpreprocessor\fi
}
\LoadClass{abntex2}%% Carregamento da classe abntex2

%% Pacotes carregados
\RequirePackage[utf8]{inputenc}%% Codificações de entrada: unix - latin1/utf8; windows - ansinew; Mac - applemax; DOS-OS/2 - cp850
\ifpdf%% Compilação com pdflatex
  \RequirePackage{cmap}%% Busca e cópia em arquivos PDF
  \RequirePackage{ae}%% Fontes virtuais para codificação de fontes T1
  \RequirePackage[pdftex]{graphics}%% Padrão gráfico de figuras
  \RequirePackage[pdftex]{graphicx}%% Aperfeiçoamentos do padrão gráfico de figuras
\else%% Compilação com latex
  \RequirePackage[T1]{fontenc}%% Codificação de fontes T1
  \RequirePackage{epic, eepic}%% Aperfeiçoamentos e extensões do ambiente figure
  \RequirePackage[dvips]{epsfig}%% Emulação de figuras (e)ps
  \RequirePackage[dvips]{graphics}%% Padrão gráfico de figuras
  \RequirePackage[dvips]{graphicx}%% Aperfeiçoamentos do padrão gráfico de figuras
\fi
\RequirePackage{fix-cm}%% Fontes "Computer Modern" em tamanhos arbitrários
\RequirePackage{hyphenat}%% Hifenização de palavras
%% As opções são definidas mais abaixo, com \citeoption
\RequirePackage[alf]{abntex2cite}%% Citações padrão ABNT (autor-data)
\ifpdf%% Compilação com pdflatex
\else%% Compilação com latex
  \@ifpackageloaded{breakurl}%% Verificação do pacote breakurl
    {\PassOptionsToPackage{hyphenbreaks}{breakurl}}{\RequirePackage[hyphenbreaks]{breakurl}}%% Quebra de linha em endereços da web
\fi
\RequirePackage{geometry}
\RequirePackage{lastpage}%% Referência da última página
\RequirePackage{algorithmic}%% Ferramenta para tipografar um algoritmo em pseudocódigo
\RequirePackage[acronym, nosuper, nowarn, sanitize={description=false}, style=index]{glossaries}%% Glossários e listas de acrônimos
\RequirePackage{nomencl}%% Listas de símbolos como uma nomenclatura
\RequirePackage{amsmath}%% Ferramentas para linguagem matemática
\RequirePackage{sistyle}%% Unidades, números e ângulos no SI
\RequirePackage{caption}%% Configuração das legendas de objetos flutuantes
\RequirePackage{xtab}%% Tabelas em múltiplas páginas
\RequirePackage{etoolbox}%% Caixa de ferramentas para programadores LaTeX usando e-TEX
\RequirePackage{indentfirst}%% Recuo do primeiro parágrafo após cabeçalho da seção
\RequirePackage{morewrites}%% Espaços adicionais para comandos \write*
%% Configurações do pacote hyperref
\hypersetup{%% Opções do pacote hyperref
  breaklinks=true,%%
  colorlinks=true,%%
  citecolor=\@cordosvinculos,%%
  filecolor=\@cordosvinculos,%%
  linkcolor=\@cordosvinculos,%%
  urlcolor=\@cordosvinculos,%%
  bookmarksopen=true,%%
  bookmarksnumbered=true,%%
  pdfdisplaydoctitle=true,%%
  pdfpagelayout=SinglePage%%
}



%% Configurações do pacote abntex2cite
\AtBeginDocument{%% Definições carregadas no início do documento
  \citeoption{abnt-emphasize=bf}
  \citeoption{abnt-etal-cite=3}
  \citeoption{abnt-etal-list=3}
  \citeoption{abnt-etal-text=it}
  \citeoption{abnt-full-initials=no}
  \citeoption{abnt-repeated-title-omit=no}
  \citeoption{abnt-thesis-year=both}
  \citeoption{abnt-url-package=url}
  \def\UrlLeft{}
  \def\UrlRight{}
  \urlstyle{same}
}


%% Logos UTFPR
\newcommand{\utfprpbtex}{UTF\kern-0.75ex\lower0.4ex\hbox{\tiny PR}\kern-0.9ex\lower-0.585ex\hbox{\tiny PB}\kern-0.1ex\TeX}
\newcommand{\utfprtex}{UTF\kern-0.75ex\lower0.4ex\hbox{\hspace{1mm}\tiny PR}\kern-0.1ex\TeX}


%% Variáveis dependentes do idioma
\ifthenelse{%% Verificação do idioma português brasileiro
  \equal{\languagename}{brazil}
  \or\equal{\languagename}{brazilian}
  \or\equal{\languagename}{portuguese}
}{%% Definições em português
  \AtBeginDocument{%% Definições carregadas no início do documento
    \newcommand{\nomefolhaderosto}{Folha de Rosto}
    \newcommand{\nomefolhadeaprovacao}{Folha de Aprovação}
    \newcommand{\nomepalavraschave}{Palavras-chave}
    \newcommand{\nomeabstract}{Abstract}
    \newcommand{\nomekeywords}{Keywords}
    \newcommand{\listalgorithmname}{Lista de Algoritmos}
    \newcommand{\algorithmname}{Algoritmo}
    \newcommand{\sourcecodename}{Listagem}
    \newcommand{\listofsourcecodesname}{Listagem de C\'odigos Fonte}
    \renewcommand{\listfigurename}{Lista de Figuras}
    \newcommand{\photographname}{Fotografia}
    \newcommand{\listphotographname}{Lista de Fotografias}
    \newcommand{\geralgraphname}{Ilustrações}
    \newcommand{\listgeralgraphname}{Lista de Ilustrações}
    \newcommand{\graphname}{Gráfico}
    \newcommand{\listgraphname}{Lista de Gráficos}
    \newcommand{\tabframedname}{Quadro}
    \newcommand{\listtabframedname}{Lista de Quadros}
    \renewcommand{\listtablename}{Lista de Tabelas}
    \newcommand{\nomefonte}{Fonte}
    \newcommand{\nomelistadeacronimos}{Lista de Abreviaturas e Siglas}
    \newcommand{\nomeabreviaturas}{Abreviaturas}
    \newcommand{\nomesiglas}{Siglas}
    \newcommand{\nomeacronimos}{Acrônimos}
    \newcommand{\nomelistadesimbolos}{Lista de Símbolos}
    \newcommand{\nomeletraslatinas}{Letras Latinas}
    \newcommand{\nomeletrasgregas}{Letras Gregas}
    \newcommand{\nomesobrescritos}{Sobrescritos}
    \newcommand{\nomesubscritos}{Subscritos}
    \newcommand{\nomenotacoes}{Notações}
    \renewcommand{\paragraphautorefname}{\subsubsectionautorefname}
    \newcommand{\apendiceautorefname}{Apêndice}
    \newcommand{\anexoautorefname}{Anexo}
    \renewcommand{\indexname}{Índice Remissivo}
    \renewcommand{\algorithmicrequire}{\textbf{requer}}
    \renewcommand{\algorithmicensure}{\textbf{inserir}}
    \renewcommand{\algorithmicend}{\textbf{finaliza}}
    \renewcommand{\algorithmicif}{\textbf{se}}
    \renewcommand{\algorithmicthen}{\textbf{então}}
    \renewcommand{\algorithmicelse}{\textbf{senão,}}
    \renewcommand{\algorithmicfor}{\textbf{para}}
    \renewcommand{\algorithmicforall}{\textbf{para todos}}
    \renewcommand{\algorithmicdo}{\textbf{faça}}
    \renewcommand{\algorithmicwhile}{\textbf{enquanto}}
    \renewcommand{\algorithmicloop}{\textbf{sequência}}
    \renewcommand{\algorithmicrepeat}{\textbf{repita}}
    \renewcommand{\algorithmicuntil}{\textbf{até}}
    \renewcommand{\algorithmicprint}{\textbf{imprime}}
    \renewcommand{\algorithmicreturn}{\textbf{retorna}}
    \renewcommand{\algorithmictrue}{\textbf{verdadeiro}}
    \renewcommand{\algorithmicfalse}{\textbf{falso}}
    \renewcommand{\glossaryname}{Glossário}
    \providetranslation{Glossary}{Glossário}
    \providetranslation{Acronyms}{Siglas}
    \providetranslation{Notation (glossaries)}{Notação}
    \providetranslation{Description (glossaries)}{Descrição}
    \providetranslation{Symbol (glossaries)}{Símbolo}
    \providetranslation{Page List (glossaries)}{Lista de Páginas}
    \providetranslation{Symbols (glossaries)}{Símbolos}
    \providetranslation{Numbers (glossaries)}{Números}
    \SIdecimalsign{,}%% Símbolo de decimal (pacote sistyle)
  }
}{%% English definitions
  \AtBeginDocument{%% Definições carregadas no início do documento
    \newcommand{\nomefolhaderosto}{Title Page}
    \newcommand{\nomefolhadeaprovacao}{Approval Term}
    \newcommand{\nomepalavraschave}{Keywords}
    \newcommand{\nomeabstract}{Resumo}
    \newcommand{\nomekeywords}{Palavras-chave}
    \newcommand{\listalgorithmname}{List of Algorithms}
    \newcommand{\algorithmname}{Algorithm}
    \newcommand{\sourcecodename}{Source Code}
    \newcommand{\listofsourcecodesname}{List of Source Code}
    \renewcommand{\listfigurename}{List of Figures}
    \newcommand{\photographname}{Photograph}
    \newcommand{\listphotographname}{List of Photographs}
    \newcommand{\geralgraphname}{Illustrations}
    \newcommand{\listgeralgraphname}{Illustrations List}
    \newcommand{\graphname}{Graph}
    \newcommand{\listgraphname}{List of Graphs}
    \newcommand{\tabframedname}{Frame}
    \renewcommand{\listtablename}{List of Tables}
    \newcommand{\listtabframedname}{List of Boards}
    \newcommand{\nomefonte}{Source}
    \newcommand{\nomelistadeacronimos}{List of Abbreviations and Acronyms}
    \newcommand{\nomeabreviaturas}{Abbreviations}
    \newcommand{\nomesiglas}{Pseudo-Acronyms}
    \newcommand{\nomeacronimos}{Acronyms}
    \newcommand{\nomelistadesimbolos}{List of Symbols}
    \newcommand{\nomeletraslatinas}{Latin Letters}
    \newcommand{\nomeletrasgregas}{Greek Letters}
    \newcommand{\nomesobrescritos}{Superscripts}
    \newcommand{\nomesubscritos}{Subscripts}
    \newcommand{\nomenotacoes}{Notations}
    \renewcommand{\paragraphautorefname}{\subsubsectionautorefname}
    \renewcommand{\appendixname}{Appendix}
    \newcommand{\apendiceautorefname}{Appendix}
    \newcommand{\anexoautorefname}{Annex}
    \renewcommand{\indexname}{Index}
  }
}
\renewcommand{\folhaderostoname}{\nomefolhaderosto}
\renewcommand{\folhadeaprovacaoname}{\nomefolhadeaprovacao}
\renewcommand{\listadesiglasname}{\nomelistadeacronimos}
\renewcommand{\listadesimbolosname}{\nomelistadesimbolos}

%% Dados do trabalho (preenchidos em variaveis.tex)
%% Os dados ficam em três grupos: tipo do trabalho, dados com um só valor e listas.

%% Tipo do trabalho
\newcommand{\TipoDeDocumento}[1]{\providecommand{\imprimirtipodedocumento}{#1}}%% Tipo de documento
\newcommand{\NivelDeFormacao}[1]{\providecommand{\imprimirniveldeformacao}{#1}}%% Nível de formação

%% Dados com um só valor: \utfpr@dado{x} cria \x{valor}, que guarda o valor em \@x.
%% Usar um dado que não foi preenchido gera um erro com o nome dele.
\newcommand{\utfpr@dado}[1]{%
  \@namedef{#1}##1{\expandafter\gdef\csname @#1\endcsname{##1}}%
  \@namedef{@#1}{\@latex@error{No \@backslashchar#1 given}\@ehc}%
}
\utfpr@dado{titleen}%% Título em inglês
\utfpr@dado{authorbib}%% Autor na referência da errata
\utfpr@dado{university}%% Instituição
\utfpr@dado{address}%% Cidade
\utfpr@dado{program}%% Curso ou programa
\utfpr@dado{degree}%% Título obtido
\utfpr@dado{degreearea}%% Área do título
\utfpr@dado{goal}%% Tipo do trabalho na natureza
\utfpr@dado{goalfulltext}%% Texto completo da natureza
\utfpr@dado{depositshortdate}%% Ano do depósito
\utfpr@dado{approvaldate}%% Data de aprovação
\utfpr@dado{licenca}%% Licença Creative Commons
%% Opcionais: sem valor padrão, só aparecem se forem preenchidos
\def\advisor#1{\gdef\@advisor{#1}}%% Orientador
\def\coadvisor#1{\gdef\@coadvisor{#1}}%% Coorientador

%% Listas: cada comando acrescenta um item e o separador é colocado automaticamente
\newcommand{\utfpr@additem}[3]{%% #1: lista; #2: separador; #3: item
  \ifx#1\@empty
    \g@addto@macro#1{#3}%
  \else
    \g@addto@macro#1{#2#3}%
  \fi
}
\newcommand*{\printauthors}{}
\newcommand*{\utfpr@palavraschave}{}
\newcommand*{\utfpr@keywords}{}
\newcommand{\addauthor}[1]{\utfpr@additem\printauthors{\\}{#1}}%% Autor
\newcommand{\addpalavrachave}[1]{\utfpr@additem\utfpr@palavraschave{; }{#1}}%% Palavra-chave
\newcommand{\addkeyword}[1]{\utfpr@additem\utfpr@keywords{; }{#1}}%% Keyword

%% Configuração de fontes
\RequirePackage{times}%% Seleção da fonte Adobe Times Roman (ou equivalente) como fonte padrão

\renewcommand{\rmdefault}{ptm}%% Fonte Adobe Times
\renewcommand{\sfdefault}{phv}%% Fonte Adobe Helvetica
\renewcommand{\ttdefault}{pcr}%% Fonte Adobe Courier


\ifthenelse{\equal{\familydefault}{\sfdefault}}{%% Fonte arial com fator de escala de 1.0 (fonte principal arial)
  \RequirePackage{helvet}%% Seleção da fonte Arial (ou equivalente) como fonte padrão
}{%% Fonte arial com fator de escala de 0.9 (fonte principal times)
  \RequirePackage[scaled=0.9]{helvet}%% Seleção da fonte Arial (ou equivalente) como fonte padrão
}
\normalsize%% Tamanho padrão de fonte
%% Sem \fontfamily nos títulos, para não misturar fontes no texto
\renewcommand{\ABNTEXpartfont}{\bfseries}%% Estilo da fonte da parte
\renewcommand{\ABNTEXpartfontsize}{\normalsize}%% Tamanho da fonte da parte
\renewcommand{\ABNTEXchapterfont}{\ABNTEXpartfont}%% Estilo da fonte do capítulo
\renewcommand{\ABNTEXchapterfontsize}{\ABNTEXpartfontsize}%% Tamanho da fonte do capítulo
%% Seção secundária em negrito
\renewcommand{\ABNTEXsectionfont}{\normalfont\bfseries}%% Estilo da fonte da seção
\renewcommand{\ABNTEXsectionfontsize}{\normalsize}%% Tamanho da fonte da seção
\renewcommand{\ABNTEXsubsectionfont}{\ABNTEXsectionfont}%% Estilo da fonte da subseção
%% Seção terciária sem negrito
\renewcommand{\ABNTEXsubsectionfontsize}{\ABNTEXsectionfontsize\normalfont}%% Tamanho da fonte da subseção
\renewcommand{\ABNTEXsubsubsectionfont}{\ABNTEXsubsectionfont}%% Estilo da fonte da subsubseção
\renewcommand{\ABNTEXsubsubsectionfontsize}{\ABNTEXsubsectionfontsize}%% Tamanho da fonte da subsubseção

%% Formatação das páginas no documento
\let\newtextual\textual%% Elementos textuais
\let\newpretextual\pretextual%% Elementos pré-textuais
\if@twoside%% Estilo de impressão para elementos textuais e pós-textuais (anverso e verso)
  \renewcommand{\textual}{\setboolean{@twoside}{true}\newtextual}%% Redefinição dos elementos textuais
\else%% Estilo de impressão para elementos textuais e pós-textuais (anverso)
  \renewcommand{\textual}{\setboolean{@twoside}{false}\newtextual}%% Redefinição dos elementos textuais
\fi
\if@pretexttwoside%% Estilo de impressão para elementos pré-textuais (anverso e verso)
  \renewcommand{\pretextual}{\setboolean{@twoside}{true}\newpretextual}%% Redefinição dos elementos pré-textuais
\else%% Estilo de impressão para elementos pré-textuais (anverso)
  \renewcommand{\pretextual}{\setboolean{@twoside}{false}\newpretextual}%% Redefinição dos elementos pré-textuais
\fi

%% Fonte reduzida: número de página, notas, legendas, fontes e tabelas
\renewcommand{\footnotesize}{\small}

%% Formatação e espaçamentos nas páginas
\newgeometry{%
  top      = 30mm,%
  left     = 30mm,%
  right    = 20mm,%
  bottom   = 20mm,%
  head     = 10mm,%
  headsep  = 10mm,%
  footskip = 5mm,%
}%
\savegeometry{standard}
\AtBeginDocument{\loadgeometry{standard}}
\frenchspacing%% Remoção de espaço adicional após ponto final
\raggedbottom%% Remoção de espaços adicionais no texto
\sloppy%% Força todas as linhas ficarem dentro das margens
\newlength{\linha}%% Escala linha
\setlength{\linha}{\baselineskip}%% Espessura da escala linha
\setlength{\parskip}{0pt}%% Espaçamento entre parágrafos
\setlength{\parindent}{15mm}%% Recuo dos parágrafos
\setlength{\abovecaptionskip}{1pt}%% Espaçamento acima da legenda
\setlength{\belowcaptionskip}{1pt}%% Espaçamento abaixo da legenda
\if@fleqn\setlength{\mathindent}{\parindent}\fi%% Recuo dos parágrafos de equações alinhadas à esquerda (em ambiente matemático)
\renewcommand{\baselinestretch}{1.5}%% Espaçamento entre linhas (1, 1,5 ou 2)

%% Formatação dos cabeçalhos
\makepagestyle{abntheadings}%% Cabeçalho
\makeevenhead{abntheadings}{\ABNTEXfontereduzida\thepage}{}{}%% Formatação do cabeçalho (par)
\makeoddhead{abntheadings}{}{}{\ABNTEXfontereduzida\thepage}%% Formatação do cabeçalho (ímpar)
\makeheadrule{abntheadings}{0pt}{\normalrulethickness}%% Formatação da regua do cabeçalho
\makepagestyle{abntchapfirst}%% Cabeçalho do início do capítulo
\makeoddhead{abntchapfirst}{}{}{\ABNTEXfontereduzida\thepage}%% Formatação do cabeçalho do início do capítulo (ímpar)

%% Capa, folha de rosto e folha de aprovação
\RequirePackage{pdfpages}%% Inclusão de páginas em PDF

% Capa, conforme modelo em https://nuvem.utfpr.edu.br/index.php/s/QMqXIH2iVMlXSKi
%
\newcommand{\coverpageone}{
	\thispagestyle{empty}
	\begin{adjustwidth}{-.5cm}{}
		\centering
		{
			\singlespacing
			\large\textbf{\allcaps{\@university}}\\
		}
		
		\vspace{4cm plus 2cm minus 2cm} 
		
		{
            \singlespacing
			\large\textbf{\allcaps{\printauthors}}\\
		}
		
		\vspace{3cm plus 1cm minus 1.5cm} 
		
		{
			\singlespacing
			\large\textbf{\allcaps{\@title}} \par 
		}
		
		\vfill 
		
		\large\textbf{\allcaps{\@address}}\par
		\large\textbf{\allcaps{\@depositshortdate}}\par
    
	\end{adjustwidth}
	
	\clearpage{\pagestyle{empty}\cleardoublepage}
}

%% Licença Creative Commons (folha de rosto)
\RequirePackage[scale=2]{ccicons}

% Criar tabela CC na folha de rosto
% #1: nome do arquivo da figura, sem extensão
% #2: Texto da licença
% #3: tamanho da figura
% #4: link da licença CC
\newcommand{\licencaCCTabela}[4]{
    \begin{tabular}[t]{@{}p{#3}@{}p{13.2cm}@{}}
        \setstretch{.6}
        \centering \includegraphics[scale=0.6]{./PreTexto/arquivos/licencasCC/#1} & \multirow{2}{*}{\setstretch{.9} \small \begin{tabular}{p{13.2cm}}\vspace{-1.2cm}#2\end{tabular}} \\
        \centering \vspace{-0.7cm} \href{#4}{~\textcolor{blue}{\small\underline{4.0 Internacional}}} &
    \end{tabular}
}


\newboolean{default}
\newcommand{\case}{}
\newcommand{\default}{}
\newenvironment{switch}[1]{%
    \setboolean{default}{true}
    \renewcommand{\case}[2]{\ifthenelse{\equal{#1}{##1}}{%
        \setboolean{default}{false}##2}{}}%
    \renewcommand{\default}[1]{\ifthenelse{\boolean{default}}{##1}{}}
}{}

\newcommand{\printlicense}[1]{
  \begin{switch}{#1}  
    \case{ccby}{
        \vspace{1cm}
        \licencaCCTabela{by}{Esta licença permite compartilhamento, remixe, adaptação e criação a partir do trabalho, mesmo para fins comerciais, desde que sejam atribuídos créditos ao(s) autor(es). Conteúdos elaborados por terceiros, citados e referenciados nesta obra não são cobertos pela licença.}{3.2cm}{https://creativecommons.org/licenses/by/4.0/deed.pt_BR}}  
    \case{ccbysa}{
        \vspace{1cm}
        \licencaCCTabela{by-sa}{    
        Esta licença permite remixe, adaptação e criação a partir do trabalho, mesmo para fins comerciais, desde que sejam atribuídos créditos ao(s) autor(es) e que licenciem as novas criações sob termos idênticos. Conteúdos elaborados por terceiros, citados e referenciados nesta obra não são cobertos pela licença.}{3.2cm}{https://creativecommons.org/licenses/by-sa/4.0/deed.pt_BR}}
    \case{ccbynd}{
        \vspace{1cm}
        \licencaCCTabela{by-nd}{
        Esta licença permite compartilhamento do trabalho, mesmo para fins comerciais, sem a possibilidade de alterá-lo, desde que sejam atribuídos créditos ao(s) autor(es). Conteúdos elaborados por terceiros, citados e referenciados nesta obra não são cobertos pela licença.}{3.2cm}{https://creativecommons.org/licenses/by-nd/4.0/deed.pt_BR}} 
    \case{ccbync}{
        \vspace{1cm}
        \licencaCCTabela{by-nc}{
        Esta licença permite remixe, adaptação e criação a partir do trabalho, para fins não comerciais, desde que sejam atribuídos créditos ao(s) autor(es). Conteúdos elaborados por terceiros, citados e referenciados nesta obra não são cobertos pela licença.}{3.2cm}{https://creativecommons.org/licenses/by-nc/4.0/deed.pt_BR}} 
    \case{ccbyncsa}{
        \vspace{1cm}
        \licencaCCTabela{by-nc-sa}{
        Esta licença permite remixe, adaptação e criação a partir do trabalho, para fins não comerciais, desde que sejam atribuídos créditos ao(s) autor(es) e que licenciem as novas criações sob termos idênticos. Conteúdos elaborados por terceiros, citados e referenciados nesta obra não são cobertos pela licença.}{3.2cm}{https://creativecommons.org/licenses/by-nc-sa/4.0/deed.pt_BR}} 
    \case{ccbyncnd}{
        \vspace{1cm}
        \licencaCCTabela{by-nc-nd}{
        Esta licença permite download e compartilhamento do trabalho desde que sejam atribuídos créditos ao(s) autor(es), sem a possibilidade de alterá-lo ou utilizá-lo para fins comerciais. Conteúdos elaborados por terceiros, citados e referenciados nesta obra não são cobertos pela licença.}{3.2cm}{https://creativecommons.org/licenses/by-nc-nd/4.0/deed.pt_BR}} 
    \default{
    % deixar sem licença, pois alguns trabalhos já foram enviados sem licença para a biblioteca.
    }  
  \end{switch}
}

% Folha de rosto conforme modelo em https://cloud.utfpr.edu.br/index.php/s/ikVG7RiFjfE3PWI
%
\newcommand{\coverpagetwo}
{
    \cleardoublepage
	\thispagestyle{empty}
	\begin{adjustwidth}{-.5cm}{}
		\begin{center}
				\singlespacing
				\large\textbf{\allcaps{\printauthors}}\\
		\end{center}
		
		% Espaço elástico 1: Idealmente ~4cm, mas encolhe bem se a lista de autores crescer
		\vspace{3.5cm plus 2cm minus 2cm}
		
		\begin{center}
			\large\textbf{\allcaps{\@title}}\par
		\end{center}
		
		\vspace{0.3cm} % Espaço fixo pequeno para o título em inglês
		\begin{center}
			\large\textbf{\@titleen}\par
		\end{center}


		\vspace{2cm plus 1cm minus 1cm}
		
		\hfill\begin{minipage}{.5\textwidth}
				\singlespacing
				\hyphenpenalty=10000
				\@goalfulltext\par
			    \@ifundefined{@advisor}{}{Orientador: \@advisor \par}
				\@ifundefined{@coadvisor}{}{Coorientador: \@coadvisor\par}
		\end{minipage}
		
		% Leva a cidade e o ano para o fim da página
		\vfill
		
		\begin{center}
			\textbf{\allcaps{\@address}}\par
			\textbf{\@depositshortdate}\par
			 
			\printlicense{\@licenca}
		\end{center}
	\end{adjustwidth}
}

\newcommand{\printevalboard}{}
\newcommand{\evalboardmember}[3]{
    \g@addto@macro\printevalboard{
        \vspace{.4cm}
        \begin{singlespacing}
            \par\noindent\rule{\textwidth}{0.4pt}\\ 
            \vspace{-0.4em}
            #1\\
            #2\\
            #3\\
        \end{singlespacing}
    }
}

%% Errata
\let\errataoriginal\errata%% Formatação do ambiente errata (original)
\renewenvironment{errata}{%% Formatação do ambiente errata
  \begin{errataoriginal}%% Ambiente errata (original)
    \vspace*{0.5\linha}%% Espaçamento vertical
    \begin{Spacing}{1.0}%% Espaçamento simples entre linhas
      \begin{flushleft}%% Alinhamento à esquerda
        \@authorbib. {\bfseries\@title\unskip}. \@depositshortdate. \pageref{LastPage}~f.
        \imprimirtipodedocumento\ (\imprimirniveldeformacao\ em \@program) --
        \@university, \@address, \@depositshortdate.
      \end{flushleft}
}{%%
    \end{Spacing}
  \end{errataoriginal}
  \cleardoublepage%% Página de verso
}

% Folha de aprovação conforme https://nuvem.utfpr.edu.br/index.php/s/wnyqFDiIY6tXc9h
%
\newcommand{\approvalpage}
{
    \cleardoublepage
	\thispagestyle{empty}
	\begin{adjustwidth}{-.5cm}{}
		\begin{center}
			\singlespacing
			\large\textbf{\allcaps{\printauthors}}\\
		\end{center}
		\vspace{10mm plus 5mm minus 5mm}
		\begin{center}
			\large\textbf{\allcaps{\@title}}\par
		\end{center}
        
        
		\vspace{4mm plus 4mm minus 2mm}
		\hfill\begin{minipage}{.5\textwidth}
				\singlespacing
				\hyphenpenalty=10000
				\@goalfulltext\par
		\end{minipage}
		\vspace{5mm plus 10mm minus 2mm}
		\begin{center}
		    {Data de aprovação: \@approvaldate}
		    \vspace{0.6cm}
		    \printevalboard
		\end{center}
		\vfill
		\begin{center}
			\textbf{\allcaps{\@address}}\par
			\textbf{\@depositshortdate}\par
		\end{center}
	\end{adjustwidth}
}

%% Dedicatória
\let\dedicatoriaoriginal\dedicatoria%% Formatação do ambiente dedicatoria (original)
\renewenvironment{dedicatoria}{%% Formatação do ambiente dedicatoria
  \begin{dedicatoriaoriginal}%% Ambiente dedicatoria (original)
    \vspace*{0.8\textheight}%% Espaçamento vertical
    \begin{flushright}%% Alinhamento à direita
      \begin{minipage}{0.5\textwidth}%% Caixa de texto
        \singlespacing
        \raggedleft
}{%%
      \end{minipage}
    \end{flushright}
  \end{dedicatoriaoriginal}
}

%% Epígrafe
\let\epigrafeoriginal\epigrafe%% Formatação do ambiente epigrafe (original)
\renewenvironment{epigrafe}{%% Formatação do ambiente epigrafe
  \begin{epigrafeoriginal}%% Ambiente epigrafe (original)
    \vspace*{0.6\textheight}%% Espaçamento vertical
    \begin{flushright}%% Alinhamento à direita
      \begin{minipage}{0.5\textwidth}%% Caixa de texto
        \singlespacing
        \raggedleft
}{%%
      \end{minipage}
    \end{flushright}
  \end{epigrafeoriginal}
  \cleardoublepage%% Página de verso
}

%% Resumo
\AtBeginDocument{%% Definições carregadas no início do documento
  \renewcommand{\abstracttextfont}{\normalfont\normalsize}%% Fonte do texto do resumo
  \setlength{\absleftindent}{0pt}%% Recuo esquerdo do resumo
  \setlength{\absrightindent}{0pt}%% Recuo direito do resumo
  \setlength{\absparindent}{0pt}%% Recuo dos parágrafos do resumo
  \setlength{\absparsep}{-10pt}%% Espaçamento entre parágrafos
}
\newcommand{\utfpr@imprimirpalavras}[2]{%% #1: rótulo; #2: lista
  \vspace{25pt}
  \par{#1:}
  \ifx#2\@empty\else#2.\fi
}
\newenvironment{resumoutfpr}{%% Formatação do ambiente resumoutfpr
  \begin{resumo}%% Ambiente resumo
    \begin{Spacing}{1}%% Espaçamento simples entre linhas
      \begin{flushleft}%% Alinhamento à esquerda
      \end{flushleft}
      \singlespacing
}{%%
      \utfpr@imprimirpalavras{\nomepalavraschave}{\utfpr@palavraschave}%
    \end{Spacing}
  \end{resumo}
}

%% Abstract
\newenvironment{abstractutfpr}{%% Formatação do ambiente abstractutfpr
  \begin{resumo}[\nomeabstract]%% Ambiente resumo (abstract)
    \begin{Spacing}{1}%% Espaçamento simples entre linhas
      \begin{flushleft}%% Alinhamento à esquerda
      \end{flushleft}
      \singlespacing
}{%%
      \utfpr@imprimirpalavras{\nomekeywords}{\utfpr@keywords}%
    \end{Spacing}
  \end{resumo}
}

%% Lista de algoritmos

\newlistof{listofalgorithms}{loa}{\listalgorithmname}%% Lista de objetos flutuantes (algoritmos)
\newlistentry{algorithm}{loa}{0}%% Entrada da lista de objetos flutuantes (algoritmo)
\newfloat{algorithm}{loa}{\algorithmname}%% Objeto flutuante (algoritmo)
\renewcommand{\cftalgorithmname}{\algorithmname\space}%% Nome da entrada na lista de objetos flutuantes (algoritmo)
\renewcommand*{\cftalgorithmaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (algoritmo)
\renewcommand{\afterloatitle}{\afterchaptertitle\vspace*{0.5\linha}}%% Espaçamento após o título da lista (algoritmo)
\setfloatadjustment{algorithm}{\centering}%% Ajuste do objeto flutuante (algoritmo)
\AtBeginEnvironment{algorithmic}{\ABNTEXfontereduzida}%% Formatação do ambiente algorithmic
\newcommand{\incluirlistadealgoritmos}{%% Definição do comando para inclusão da lista de algoritmos
  \pdfbookmark[0]{\listalgorithmname}{loa}%% Marcador
  \begin{Spacing}{1.5}%% Espaçamento de 1,5 entre linhas
    \listofalgorithms*%% Impressão da lista de algoritmos
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

%% Listagem de Códigos fonte
\usepackage[procnames]{listings}%% procnames: colore o nome depois de def, module, function...
%% Código como ilustração: a NBR 14724:2024 (5.1) só permite cores nas ilustrações, e a UTFPR usa tamanho 10 no corpo delas
\lstset{ 
  numbers=left,
  numberstyle=\color{codigolinha},
  numbersep=6pt,
  basicstyle=\linespread{1}\fontsize{10}{12}\normalfont\renewcommand*{\ttdefault}{lmtt}\ttfamily,%% Latin Modern Mono. Sem o \renewcommand*, o listings troca - e * por sinais que não servem para copiar o código
  keywordstyle=\bfseries\color{codigopalavra},%% Negrito e itálico mantêm o destaque na impressão sem cor
  keywordstyle=[2]\color{codigotipo},
  keywordstyle=[3]\color{codigofuncao},
  emphstyle=\color{codigofuncao},
  procnamestyle=\color{codigofuncao},
  identifierstyle=\utfpr@codigonome,
  commentstyle=\itshape\color{codigocomentario},
  stringstyle=\color{codigotexto},
  columns=fullflexible,
  upquote=true,
  breaklines=true,
  frame=single,
  rulecolor=\color{codigomoldura},
  framesep=4pt,
  xleftmargin=31pt,%% Mantém a moldura e os números dentro das margens
  framexleftmargin=26pt,
  xrightmargin=5pt,
  keepspaces=true,
  showspaces=false, 
  showstringspaces=false,
  showtabs=false,
  tabsize=2,
  aboveskip=0.75em,
  belowcaptionskip=0em,
  belowskip=0em,
  literate=
    {á}{{\'a}}1
    {à}{{\`a}}1
    {â}{{\^a}}1
    {ã}{{\~a}}1
    {é}{{\'e}}1
    {ê}{{\^e}}1
    {í}{{\'i}}1
    {ó}{{\'o}}1
    {ô}{{\^o}}1
    {õ}{{\~o}}1
    {ú}{{\'u}}1
    {ü}{{\"u}}1
    {ç}{{\c{c}}}1
    {Á}{{\'A}}1
    {À}{{\`A}}1
    {Â}{{\^A}}1
    {Ã}{{\~A}}1
    {É}{{\'E}}1
    {Ê}{{\^E}}1
    {Í}{{\'I}}1
    {Ó}{{\'O}}1
    {Ô}{{\^O}}1
    {Õ}{{\~O}}1
    {Ú}{{\'U}}1
    {Ü}{{\"U}}1
    {Ç}{{\c{C}}}1
}
%% Números (0xFF, 8'd0) também chegam aqui como nomes: o primeiro caractere separa os dois
\newcommand{\utfpr@codigonome}{%
  \expandafter\utfpr@codigoinicial\the\lst@token\relax\@nil
}
\def\utfpr@codigoinicial#1#2\@nil{%
  \ifcat\noexpand#1\relax
    \color{codigonome}%
  \else\ifnum`#1>47 \ifnum`#1<58
    \color{codigovalor}%
  \else
    \color{codigonome}%
  \fi\else
    \color{codigonome}%
  \fi\fi
}
%% Copia o dialeto padrão para [base], pois ele muda com a versão do listings (no Python, sem nome ou [2]).
%% Sem a cópia, a nova definição de VHDL e Verilog chamaria a si mesma
\lstloadlanguages{VHDL,Verilog,Python}
\@for\utfpr@lang:=VHDL,Verilog,Python\do{%
  \expandafter\lst@FindAlias\expandafter[\expandafter]\expandafter{\utfpr@lang}%
  \expandafter\let\csname lstlang@\lst@malias$base\expandafter\endcsname
    \csname lstlang@\lst@malias$\lst@oalias\endcsname
}
%% Separa tipos [2] e funções conhecidas [3] das palavras-chave e trata os dígitos como parte dos nomes
\lstdefinelanguage[utfpr]{C}[ANSI]{C}{
  alsoletter={0123456789},
  deletekeywords={char,double,float,int,long,short,signed,unsigned,void},
  morekeywords=[2]{bool,char,double,float,int,long,short,signed,size_t,unsigned,void,
    int8_t,int16_t,int32_t,int64_t,uint8_t,uint16_t,uint32_t,uint64_t},
  morekeywords=[3]{calloc,fclose,fopen,fprintf,free,main,malloc,printf,scanf,sqrt,strlen}
}
\lstdefinelanguage[utfpr]{C++}[ISO]{C++}{
  alsoletter={0123456789},
  deletekeywords={bool,char,double,float,int,long,short,signed,unsigned,void},
  morekeywords=[2]{bool,char,double,float,int,long,short,signed,size_t,string,unsigned,vector,void,
    int8_t,int16_t,int32_t,int64_t,uint8_t,uint16_t,uint32_t,uint64_t},
  morekeywords=[3]{main,printf,sqrt}
}
\lstdefinelanguage[utfpr]{VHDL}[base]{VHDL}{
  alsoletter={0123456789},
  procnamekeys={function,procedure,entity},
  morekeywords=[2]{bit,bit_vector,boolean,character,integer,natural,positive,real,signed,
    std_logic,std_logic_vector,std_ulogic,string,time,unsigned},
  morekeywords=[3]{falling_edge,resize,rising_edge,to_integer,to_signed,to_unsigned}
}
\lstdefinelanguage[utfpr]{Verilog}[base]{Verilog}{
  alsoletter={0123456789'},
  procnamekeys={module},
  deletekeywords={integer,real,reg,time,wire},
  morekeywords=[2]{integer,logic,real,reg,time,wire}
}
\lstdefinelanguage[utfpr]{Python}[base]{Python}{
  alsoletter={0123456789},
  procnamekeys={def,class},
  deletekeywords={access,exec,print},
  morekeywords={as,assert,async,await,False,None,nonlocal,True,with,yield},
  deletekeywords=[2]{abs,all,any,enumerate,filter,input,isinstance,len,map,max,min,open,range,
    reversed,round,sorted,sum,zip},
  morekeywords=[3]{abs,all,any,enumerate,filter,input,isinstance,len,map,max,min,open,print,range,
    reversed,round,sorted,sum,zip}
}
\lstset{defaultdialect=[utfpr]C,defaultdialect=[utfpr]C++,defaultdialect=[utfpr]VHDL,
  defaultdialect=[utfpr]Verilog,defaultdialect=[utfpr]Python}
\newfloat[chapter]{sourcecode}{loc}{\sourcecodename}
\newlistof{listofsourcecodes}{loc}{\listofsourcecodesname}
\newlistentry{sourcecode}{loc}{0}

% configurações para atender às regras da ABNT
\setfloatadjustment{sourcecode}{\centering}
\counterwithout{sourcecode}{chapter}
\renewcommand{\cftsourcecodename}{\sourcecodename\space} 
\renewcommand*{\cftsourcecodeaftersnum}{\hfill--\hfill}

\newcommand{\incluirlistadecodigosfonte}{%% Definição do comando para inclusão da lista de códigos-fonte
  \pdfbookmark[0]{\listofsourcecodesname}{loc}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \listofsourcecodes*
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

% lista de figuras em negrito
\renewcommand{\cftfigurepagefont}{\bfseries}
\renewcommand{\cftfigurefont}{\bfseries}
% lista tabelas em negrito
\renewcommand{\cfttablepagefont}{\bfseries}
\renewcommand{\cfttablefont}{\bfseries}
% lista de código fonte em negrito
\renewcommand{\cftsourcecodepagefont}{\bfseries}
\renewcommand{\cftsourcecodefont}{\bfseries}


%% Lista de Figuras
\renewcommand*{\cftfigureaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (figura)
\renewcommand{\afterloftitle}{\afterchaptertitle\vspace*{0.5\linha}}%% Espaçamento após o título da lista (figura)
\setfloatadjustment{figure}{\centering}%% Ajuste do objeto flutuante (figura)
\newcommand{\incluirlistadefiguras}{%% Definição do comando para inclusão da lista de figuras
  \pdfbookmark[0]{\listfigurename}{lof}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \listoffigures*%% Impressão da lista de figuras
    
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

%% Lista de Fotografias


\newlistof{listofphotographs}{lop}{\listphotographname}%% Lista de objetos flutuantes (fotografia)
\newlistentry{photograph}{lop}{0}%% Entrada da lista de objetos flutuantes (fotografia)
\newfloat{photograph}{lop}{\photographname}%% Objeto flutuante (fotografia)
\renewcommand{\cftphotographname}{\photographname\space}%% Nome da entrada na lista de objetos flutuantes (fotografia)
\renewcommand*{\cftphotographaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (fotografia)
\setfloatadjustment{photograph}{\centering}%% Ajuste do objeto flutuante (fotografia)

% lista de fotografias em negrito
\renewcommand{\cftphotographpagefont}{\bfseries}
\renewcommand{\cftphotographfont}{\bfseries}

\newcommand{\incluirlistadefotografias}{%% Definição do comando para inclusão da lista de fotografias
  \pdfbookmark[0]{\listphotographname}{lop}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \listofphotographs*%% Impressão da lista de fotografias
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

%% Lista Geral


\newlistof{listofgeralgraphs}{loge}{\listgeralgraphname}%% Lista de objetos flutuantes (geral)
\newlistentry{geralgraph}{loge}{0}%% Entrada da lista de objetos flutuantes (geral)
\newfloat{geralgraph}{loge}{\geralgraphname}%% Objeto flutuante (geral)
\renewcommand{\cftgeralgraphname}{\geralgraphname\space}%% Nome da entrada na lista de objetos flutuantes (geral)
\renewcommand*{\cftgeralgraphaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (geral)
\setfloatadjustment{geralgraph}{\centering}%% Ajuste do objeto flutuante (geral)

% lista de ilustrações em negrito
\renewcommand{\cftgeralgraphpagefont}{\bfseries}
\renewcommand{\cftgeralgraphfont}{\bfseries}

\newcommand{\incluirlistadeilustracoes}{%% Definição do comando para inclusão da lista de ilustrações
   \pdfbookmark[0]{\listgeralgraphname}{loge}%% Marcador
   \begin{Spacing}{1}%% Espaçamento simples entre linhas
     \listofgeralgraphs*%% Impressão da lista 
  \end{Spacing}
   \cleardoublepage%% Página de verso
 }


%% Lista de Gráficos
\newlistof{listofgraphs}{loh}{\listgraphname}%% Lista de objetos flutuantes (gráfico)
\newlistentry{graph}{loh}{0}%% Entrada da lista de objetos flutuantes (gráfico)
\newfloat{graph}{loh}{\graphname}%% Objeto flutuante (gráfico)
\renewcommand{\cftgraphname}{\graphname\space}%% Nome da entrada na lista de objetos flutuantes (gráfico)
\renewcommand*{\cftgraphaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (gráfico)
\setfloatadjustment{graph}{\centering}%% Ajuste do objeto flutuante (gráfico)

% lista de gráficos em negrito
\renewcommand{\cftgraphpagefont}{\bfseries}
\renewcommand{\cftgraphfont}{\bfseries}

\newcommand{\incluirlistadegraficos}{%% Definição do comando para inclusão da lista de gráficos
  \pdfbookmark[0]{\listgraphname}{loh}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \listofgraphs*%% Impressão da lista de gráficos
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

%% Lista de quadros
\newlistof{listoftabframeds}{lod}{\listtabframedname}{}%% Lista de objetos flutuantes (quadro)
\newlistentry{tabframed}{lod}{0}%% Entrada da lista de objetos flutuantes (quadro)
\newfloat{tabframed}{lod}{\tabframedname}%% Objeto flutuante (quadro)
\renewcommand{\cfttabframedname}{\tabframedname\space}%% Nome da entrada na lista de objetos flutuantes (quadro)
\renewcommand*{\cfttabframedaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (quadro)
\renewcommand{\afterlodtitle}{\afterchaptertitle\vspace*{0.5\linha}}%% Espaçamento após o título da lista (quadro)
\setfloatadjustment{tabframed}{\centering}%% Ajuste do objeto flutuante (quadro)

% lista de quadros em negrito
\renewcommand{\cfttabframedpagefont}{\bfseries}
\renewcommand{\cfttabframedfont}{\bfseries}

\newcommand{\incluirlistadequadros}{%% Definição do comando para inclusão da lista de quadros
  \pdfbookmark[0]{\listtabframedname}{lod}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \listoftabframeds*%% Impressão da lista de quadros
  \end{Spacing}
  \cleardoublepage%% Página de verso
}


%% Lista de tabelas
\renewcommand*{\cfttableaftersnum}{~~--~~}%% Conteúdo após a entrada na lista de objetos flutuantes (tabela)
\renewcommand{\afterlottitle}{\afterchaptertitle\vspace*{0.5\linha}}%% Espaçamento após o título da lista (tabela)
\setfloatadjustment{table}{\centering}%% Ajuste do objeto flutuante (tabela)
\AtBeginEnvironment{tabular}{\ABNTEXfontereduzida}%% Formatação do ambiente tabular
\AtBeginEnvironment{tabularx}{\ABNTEXfontereduzida}%% Formatação do ambiente tabularx
\AtBeginEnvironment{longtable}{\linespread{1}\ABNTEXfontereduzida}%% Formatação do ambiente longtable
\setlength\LTcapwidth{\textwidth}%% Largura do \parbox contendo a legenda do ambiente longtable
\setlength\LTleft{0pt}%% Largura da margem esquerda do ambiente longtable
\setlength\LTright{0pt}%% Largura da margem direita do ambiente longtable
\newcommand{\incluirlistadetabelas}{%% Definição do comando para inclusão da lista de tabelas
  \pdfbookmark[0]{\listtablename}{lot}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \listoftables*%% Impressão da lista de tabelas
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

%% Lista de abreviaturas, siglas e acrônimos (configuração do arquivo ./PreTexto/lista-acronimos.tex)
\newcommand{\listadeabrevsiglaseacr}{%% Formatação da lista de abreviaturas, siglas e acrônimos
  \pretextualchapter{\nomelistadeacronimos}%% Estilo da página e marcador
  \vspace*{7.5pt}%% Espaçamento vertical
}
\newenvironment{listadeabreviaturas}{%% Formatação do ambiente listadeabreviaturas
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \section*{\nomeabreviaturas}%% Seção abreviaturas
    \begin{xtabular}{@{}p{25mm}@{}p{135mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}
\newenvironment{listadesiglas}{%% Formatação do ambiente listadesiglas
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \section*{}%% Seção siglas
    \begin{xtabular}{@{}p{25mm}@{}p{135mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}
\newenvironment{listadeacronimos}{%% Formatação do ambiente listadeacronimos
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \section*{\nomeacronimos}%% Seção acrônimos
    \begin{xtabular}{@{}p{25mm}@{}p{135mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}

%% Lista de abreviaturas, siglas e acrônimos (configuração do pacote glossaries)
\newcommand{\pseudoacronymtype}{sigla}%% Tipo de acrônimo (sigla)
\newcommand{\abbreviationtype}{abreviatura}%% Tipo de acrônimo (abreviatura)
\newglossary[alg2]{\pseudoacronymtype}{acr2}{acn2}{\nomesiglas}%% Subtipo de glossário (siglas)
\newglossary[alg3]{\abbreviationtype}{acr3}{acn3}{\nomeabreviaturas}%% Subtipo de glossário (abreviaturas)
\newcommand{\imprimirlistadeacronimos}{%% Definição do comando para inclusão da lista de abreviaturas, siglas e acrônimos
  \newglossarystyle{myxtab}{%% Estilo de glossário personalizado
    \glossarystyle{long}%% Estilo de glossário base
    \renewcommand*{\glossaryheader}{}%% Conteúdo do cabeçalho do glossário
    \renewcommand*{\glsgroupheading}[1]{}%% Conteúdo do cabeçalho de itens no glossário
    \renewcommand*{\glsgroupskip}{}%% Espaçamento entre itens
    \renewcommand*{\glspostdescription}{}%% Remoção do ponto no final das descrições do glossário
    \renewcommand*{\glossarypreamble}{\vspace*{0pt}}%% Definição de comandos antes do glossário
    \renewcommand*{\glossarypostamble}{\vspace*{0pt}}%% Definição de comandos após o glossário
    \setglossarysection{section}%% Estilo de seção do glossário
    \setlength{\glsdescwidth}{135mm}%% Comprimento da descrição
    \setlength{\glspagelistwidth}{0pt}%% Comprimento da lista de páginas
    \renewenvironment{theglossary}{%% Formatação do glossário
      \begin{Spacing}{1}%% Espaçamento simples entre linhas
        \begin{xtabular}{@{}p{25mm}@{}p{\glsdescwidth}}%% Ambiente xtabular
    }{%%
        \end{xtabular}
      \end{Spacing}
    }
  }
  \pretextualchapter{\nomelistadeacronimos}%% Marcador
  \printglossary[type = \abbreviationtype, title = {}, style = myxtab, nonumberlist = true]%% Lista de abreviaturas
  \printglossary[type = \pseudoacronymtype, title = {}, style = myxtab, nonumberlist = true]%% Lista de siglas
  \printglossary[type = \acronymtype, title = {}, style = myxtab, nonumberlist = true ]%% Lista de acrônimos
  \cleardoublepage%% Página de verso
}
\newcommand{\abreviatura}[3]{\newacronym[type = \abbreviationtype]{#1}{#2}{#3}}%% Entrada de abreviatura
\newcommand{\sigla}[3]{\newacronym[type = \pseudoacronymtype]{#1}{#2}{#3}}%% Entrada de sigla
\newcommand{\acronimo}[3]{\newacronym[type = \acronymtype]{#1}{#2}{#3}}%% Entrada de acrônimo

%% Lista de abreviaturas, siglas e acrônimos
\newcommand{\incluirlistadeacronimos}[1]{%% Definição do comando para inclusão da lista de abreviaturas, siglas e acrônimos
  \ifthenelse{\equal{#1}{file}}{%% Lista de abreviaturas, siglas e acrônimos usando arquivo
    \include{./PreTexto/lista-acronimos}%% Impressão da lista de abreviaturas, siglas e acrônimos
    \cleardoublepage%% Página de verso
  }{%%
    \ifthenelse{\equal{#1}{glossaries}}{%% Lista de abreviaturas, siglas e acrônimos através do pacote glossaries
      \imprimirlistadeacronimos%% Impressão da lista de abreviaturas, siglas e acrônimos
    }{}%% Desativa lista de abreviaturas, siglas e acrônimos
  }
}

%% Lista de símbolos (configuração do arquivo ./PreTexto/lista-simbolos.tex)
\newcommand{\unidade}[1]{\SI{}{[#1]}}%% Formatação da unidade na lista de símbolos
\newcommand{\listadesimbolos}{%% Formatação da lista de símbolos
  \pretextualchapter{\listadesimbolosname}%% Estilo da página e marcador
  \vspace*{7.5pt}%% Espaçamento vertical
}
\newenvironment{listadeletraslatinas}{%% Formatação do ambiente listadeletraslatinas
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \section*{\nomeletraslatinas}%% Seção letras latinas
    \begin{xtabular}{@{}p{25mm}@{}p{110mm}@{}>{\hspace*{\fill}}p{25mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}
\newenvironment{listadeletrasgregas}{%% Formatação do ambiente listadeletrasgregas
  \begin{Spacing}{1.0}%% Espaçamento simples entre linhas
    \section*{\nomeletrasgregas}%% Seção letras gregas
    \begin{xtabular}{@{}p{25mm}@{}p{110mm}@{}>{\hspace*{\fill}}p{25mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}
\newenvironment{listadesobrescritos}{%% Formatação do ambiente listadesobrescritos
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \section*{\nomesobrescritos}%% Seção sobrescritos
    \begin{xtabular}{@{}p{25mm}@{}p{110mm}@{}>{\hspace*{\fill}}p{25mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}
\newenvironment{listadesubscritos}{%% Formatação do ambiente listadesubscritos
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \section*{\nomesubscritos}%% Seção subscritos
    \begin{xtabular}{@{}p{25mm}@{}p{110mm}@{}>{\hspace*{\fill}}p{25mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}
\newenvironment{listadenotacoes}{%% Formatação do ambiente listadenotacoes
  \begin{Spacing}{1.0}%% Espaçamento simples entre linhas
    \section*{\nomenotacoes}%% Seção notações
    \begin{xtabular}{@{}p{25mm}@{}p{110mm}@{}>{\hspace*{\fill}}p{25mm}}%% Ambiente xtabular
}{%%
    \end{xtabular}
  \end{Spacing}
  \vspace*{0pt}%% Espaçamento vertical
}

%% Lista de símbolos (configuração do pacote nomencl)
\newlength{\rmnomlabel}%% Escala espaçamento do rótulo de símbolo
\setlength{\nomlabelwidth}{23mm}%% Largura do rótulo do símbolo
\setlength{\rmnomlabel}{\nomlabelwidth+\labelsep}%% Tamanho da escala espaçamento do rótulo de símbolo
\setlength{\nomitemsep}{-2.75pt}%% Tamanho do espaçamento entre itens da lista de símbolo
\newcommand{\nomunit}[1]{\abntex@ifnotempty{#1}{\renewcommand{\nomentryend}{\hspace*{\fill}\SI{}{[#1]}}}}%% Unidade do símbolo
\renewcommand{\nomgroup}[1]{%% Grupos de símbolos
  \ifthenelse{\equal{#1}{A}}{\item[\normalfont\normalsize\MakeUppercase{\nomeletraslatinas}]}%% Letras latinas
    {\ifthenelse{\equal{#1}{B}}{\item[\normalfont\normalsize\MakeUppercase{\nomeletrasgregas}]}%% Letras gregas
      {\ifthenelse{\equal{#1}{C}}{\item[\normalfont\normalsize\MakeUppercase{\nomesobrescritos}]}%% Sobrescritos
        {\ifthenelse{\equal{#1}{D}}{\item[\normalfont\normalsize\MakeUppercase{\nomesubscritos}]}%% Subscritos
          {\ifthenelse{\equal{#1}{E}}{\item[\normalfont\normalsize\MakeUppercase{\nomenotacoes}]}%% Notações
            {}}}}\vspace*{12.25pt}}
  \item[]\vspace*{12.25pt}
}
\renewcommand{\thenomenclature}{%% Inicialização da formatação da lista de símbolos
  \pretextualchapter{\listadesimbolosname}%% Estilo da página e marcador
  \vspace*{12pt}%% Espaçamento vertical
  \nompreamble%% Pré-texto da nomeclatura
  \begin{Spacing}{0.0}%% Espaçamento simples entre linhas
  \list{}{%% Estilo da lista de itens
    \labelwidth\nom@tempdim
    \leftmargin\labelwidth
    \advance\leftmargin\labelsep
    \itemsep\nomitemsep
    \let\makelabel\nomlabel
  }
}
\renewcommand{\endthenomenclature}{%% Finalização da formatação da lista de símbolos
  \endlist
  \nompostamble%% Pós-Texto da nomeclatura
  \end{Spacing}
  \cleardoublepage%% Página de verso
}
\newcommand{\letralatina}[4]{\nomenclature[A#1]{$#2$}{#3 \nomunit{#4}}}%% Entrada de letra latina
\newcommand{\letragrega}[4]{\nomenclature[B#1]{$#2$}{#3 \nomunit{#4}}}%% Entrada de letra grega
\newcommand{\sobrescrito}[4]{\nomenclature[C#1]{$#2$}{#3 \nomunit{#4}}}%% Entrada de sobrescrito
\newcommand{\subscrito}[4]{\nomenclature[D#1]{$#2$}{#3 \nomunit{#4}}}%% Entrada de subscrito
\newcommand{\notacao}[4]{\nomenclature[E#1]{$#2$}{#3 \nomunit{#4}}}%% Entrada de notação

%% Lista de símbolos
\newcommand{\incluirlistadesimbolos}[1]{%% Definição do comando para inclusão da lista de símbolos
  \ifthenelse{\equal{#1}{file}}{%% Lista de símbolos usando arquivo
    \include{./PreTexto/lista-simbolos}%% Impressão da lista de símbolos
    \cleardoublepage%% Página de verso
  }{%%
    \ifthenelse{\equal{#1}{nomencl}}{%% Lista de símbolos através do pacote nomencl
      \printnomenclature%% Impressão da lista de símbolos
    }{}%% Desativa lista de símbolos
  }
}

%% Sumário
\settocpreprocessor{part}{%% Título da parte no sumário em letras maíusculas
  \let\tempf@rtoc\f@rtoc\def\f@rtoc{\texorpdfstring{\MakeTextUppercase{\tempf@rtoc}}{\tempf@rtoc}}%%
}
\settocpreprocessor{chapter}{%% Título do capítulo no sumário em letras maíusculas
  \let\tempf@rtoc\f@rtoc\def\f@rtoc{\texorpdfstring{\MakeTextUppercase{\tempf@rtoc}}{\tempf@rtoc}}%%
}

\renewcommand{\cftpartfont}{\normalfont\normalsize\bfseries}%% Estilo da parte no sumário
\renewcommand{\cftchapterfont}{\normalfont\normalsize\bfseries}%% Estilo do capítulo no sumário
% seção secundária do sumário em negrito
\renewcommand{\cftsectionfont}{\normalfont\normalsize\scshape\bfseries}%% Estilo da seção no sumário (o título usa \l@section)
\renewcommand{\cftsubsectionfont}{\normalfont\normalsize}%% Estilo da subseção no sumário
\renewcommand{\cftsubsubsectionfont}{\normalfont\normalsize}%% Estilo da subsubseção no sumário
\renewcommand{\cftparagraphfont}{\normalfont\normalsize\itshape}%% Estilo do parágrafo no sumário
\renewcommand{\cftsubparagraphfont}{\normalfont\normalsize}%% Estilo do subparágrafo no sumário
\renewcommand{\cftpartpagefont}{\normalfont\normalsize\bfseries}%% Estilo da página da parte no sumário
\renewcommand{\cftchapterpagefont}{\normalfont\normalsize\bfseries}%% Estilo da página do capítulo no sumário
\renewcommand{\cftsectionpagefont}{\normalfont\normalsize}%% Estilo da página da seção no sumário
\renewcommand{\cftsubsectionpagefont}{\normalfont\normalsize}%% Estilo da página da subseção no sumário
\renewcommand{\cftsubsubsectionpagefont}{\normalfont\normalsize}%% Estilo da página da subsubseção no sumário
\renewcommand{\cftparagraphpagefont}{\normalfont\normalsize}%% Estilo da página do parágrafo no sumário
\renewcommand{\cftsubparagraphpagefont}{\normalfont\normalsize}%% Estilo da página do subparágrafo no sumário
  \setlength{\cftpartindent}{0pt}%% Recuo do título da parte
  \setlength{\cftchapterindent}{0pt}%% Recuo do título do capítulo
  \setlength{\cftsectionindent}{0pt}%% Recuo do título da seção
  \setlength{\cftsubsectionindent}{0pt}%% Recuo do título da subseção
  \setlength{\cftsubsubsectionindent}{0pt}%% Recuo do título da subsubseção
  \setlength{\cftparagraphindent}{0pt}%% Recuo do título do parágrafo
  \setlength{\cftsubparagraphindent}{0pt}%% Recuo do título do subparágrafo
\setlength{\cftbeforepartskip}{2em\@plus\p@}%% Remoção de espaço adicional antes de uma parte nas listas
\setlength{\cftbeforechapterskip}{0.1em\@plus\p@}%% Remoção de espaço adicional antes de um capítulo nas listas
\renewcommand*{\insertchapterspace}{}%% Remoção do espaço vertical de um capítulo nas listas
\renewcommand{\aftertoctitle}{\afterchaptertitle\vspace*{-0.25\linha}}%% Espaçamento após o título do sumário
\newcommand{\incluirsumario}{%% Definição do comando para inclusão do sumário
  \pdfbookmark[0]{\contentsname}{toc}%% Marcador
  \begin{Spacing}{1}%% Espaçamento simples entre linhas
    \tableofcontents*%% Impressão do sumário
  \end{Spacing}
  \cleardoublepage%% Página de verso
}

%% Referências
\let\arquivosdereferencias\bibliography%% Arquivos da lista de referências
\renewcommand{\prebibhook}{\vspace*{0.5\linha}}%% Conteúdo após o título da lista de referências
\renewcommand{\bibsection}{%% Formatação da lista de referências
  \chapter*{\bibname}
  \bibmark
  \singlespacing
  \ifnobibintoc\else
    \phantomsection
    \addcontentsline{toc}{chapter}{\texorpdfstring{\uppercase{\bibname}}{\bibname}}%% Adição da lista de referências ao sumário
  \fi
  \prebibhook
}
\setlength{\bibitemsep}{0.1\linha}%% Espaçamento entre itens da lista de referências

%% Glossário
\renewcommand*{\glsseeformat}[3][\seename]{{#1}\space\glsseelist{#2}.}%% Formatação do texto "veja..." no glossário
\newcommand{\incluirglossario}{%% Definição do comando para inclusão do glossário
  \setlength{\glstreeindent}{\parindent}%% Recuo dos itens do glossário
  \cleardoublepage%% Página de verso
  \phantomsection%% Atalho do sumário
  \addcontentsline{toc}{chapter}{\texorpdfstring{\uppercase{\glossaryname}}{\glossaryname}}%% Adição do glossário ao sumário
  \printglossary%% Impressão do glossário
}

%% Apêndices
\newenvironment{arquivosdeapendices}{%% Definição do ambiente arquivosdeapendices
  \begin{apendicesenv}%% Ambiente apendicesenv
    \renewcommand{\appendixtocname}{%% Nome da parte apêndices no sumário
      \texorpdfstring{\uppercase{\apendicesname}}{\apendicesname}%%
    }
    \setlength{\afterchapskip}{\linha}%% Espaçamento após o título
}{%%
  \end{apendicesenv}
}

%% Anexos
\newenvironment{arquivosdeanexos}{%% Definição do ambiente arquivosdeanexos
  \renewcommand{\Hy@appendixstring}{anexo}%% Definição do comando para o rótulo anexo
  \xdef\Hy@chapapp{\Hy@appendixstring}%% Definição do rótulo anexo
    \begin{anexosenv}%% Ambiente anexosenv
      \renewcommand{\appendixtocname}{%% Nome da parte anexos no sumário
      \texorpdfstring{\uppercase{\anexosname}}{\anexosname}%%
    }
    \setlength{\afterchapskip}{\linha}%% Espaçamento após o título
}{%%
  \end{anexosenv}
}



%% Índice
\newcommand{\incluirindice}{%% Definição do comando para inclusão do índice
  \renewenvironment{theindex}{%% Formatação do índice
    \clearforchapter
    \if@twocolumn\@restonecolfalse\else\@restonecoltrue\fi
    \ifonecolindex
      \onecolumn
      \chapter*{\indexname}
      \preindexhook
    \else
      \setlength{\columnseprule}{\indexrule}
      \setlength{\columnsep}{\indexcolsep}
      \twocolumn[\@makeschapterhead{\indexname}\preindexhook]
    \fi
    \indexmark
    \ifnoindexintoc\else
      \phantomsection
      \addcontentsline{toc}{chapter}{\texorpdfstring{\uppercase{\indexname}}{\indexname}}%% Adição do índice ao sumário
    \fi
    \thispagestyle{indextitlepagestyle}\parindent\z@
    \parskip\z@\@plus 0.3\p@\relax
    \let\item\@idxitem
  }{%%
    \if@restonecol\onecolumn\else\twocolumn\fi
  }
  \bookmarksetup{startatroot}%% Capítulos após este comando criam marcadores do pdf na raiz
  \printindex%% Impressão do índice
  \cleardoublepage%% Página de verso
}

%% Partes
\renewcommand{\partnamefont}{\normalfont\normalsize\bfseries\MakeUppercase}%% Fonte do nome da parte
\renewcommand{\partnumfont}{\normalfont\normalsize\bfseries\MakeUppercase}%% Fonte da página da parte
\renewcommand{\parttitlefont}{\normalfont\normalsize\bfseries\MakeUppercase}%% Fonte do título da parte

%% Parágrafos
\setparaheadstyle{\normalfont\normalsize\itshape}%% Estilo do título do parágrafo
\setafterparaskip{\aftersubsubsecskip}%% Espaçamento após título do parágrafo

%% Espaçamentos em capítulos, seções, subseções, subsubseções, parágrafos e subparágrafos
\setlength{\beforechapskip}{0pt}%% Espaçamento antes do título do capítulo
\setlength{\afterchapskip}{\linha}%% Espaçamento após o título do capítulo
\setlength{\beforesecskip}{\linha}%% Espaçamento antes do título da seção
\setlength{\aftersecskip}{\linha}%% Espaçamento após o título da seção
\setlength{\beforesubsecskip}{\linha}%% Espaçamento antes do título da subseção
\setlength{\aftersubsecskip}{\linha}%% Espaçamento após o título da subseção
\setlength{\beforesubsubsecskip}{\linha}%% Espaçamento antes do título da subsubseção
\setlength{\aftersubsubsecskip}{\linha}%% Espaçamento após o título da subsubseção
\setlength{\beforeparaskip}{\linha}%% Espaçamento antes do título do parágrafo
\setlength{\afterparaskip}{\linha}%% Espaçamento após o título do parágrafo
\setlength{\beforesubparaskip}{\linha}%% Espaçamento antes do título do subparágrafo
\setlength{\aftersubparaskip}{\linha}%% Espaçamento após o título do subparágrafo


%% Níveis de seções no documento e no sumário
\setsecnumdepth{all}%% Utilizado no documento
\maxsecnumdepth{all}%% Máximo no documento
\maxtocdepth{all}%% Utilizado no sumário
\settocdepth{all}%% Máximo no sumário

%% Estilo de numeração de algoritmos, figuras, tabelas e equações
\counterwithout{algorithm}{chapter}%% Numeração contínua ao longo dos capítulos para algoritmos
\counterwithout{figure}{chapter}%% Numeração contínua ao longo dos capítulos para figuras
\counterwithout{table}{chapter}%% Numeração contínua ao longo dos capítulos para tabelas
\counterwithout{equation}{chapter}%% Numeração contínua ao longo dos capítulos para equações

%% Legendas de objetos flutuantes
\hangcaption%% Recuo do texto das legendas
\if@legendascentralizadas%% Alinhamento das legendas centralizado
  \gdef\@captionjustification{on}%% Ativa alinhamento justificado
  \captionstyle{}%% Estilo das legendas
\else%% Alinhamento das legendas à esquerda
  \gdef\@captionjustification{off}%% Desativa alinhamento justificado
  \captionstyle[\raggedright]{\raggedright}%% Estilo das legendas
\fi
\captiondelim{\space--\space}%% Delimitador das legendas
\captionnamefont{\ABNTEXfontereduzida\bfseries}%% Fonte do nome das legendas
\captiontitlefont{\ABNTEXfontereduzida\bfseries}%% Fonte do título das legendas
\captionsetup{%% Formatação das legendas
  justification=centering,
  format=hang,%%
  singlelinecheck=\@captionjustification,%%
  font={footnotesize,bf,singlespacing},%%
  labelfont={footnotesize,bf,singlespacing},%%
  textfont={footnotesize,bf,singlespacing},%%
  labelsep={endash},%%
  skip=1pt%%
}

% tamanho da linha de cima da nota de rodapé
\renewcommand{\footnoterule}{\kern-3pt \hrule width 5cm \kern 2.6pt}

% comando fonte - se deixar em branco (ex. \fonte{} - sem espaço) será preenchido automático com autor e ano.
% comandos para figuras e tabelas com fonte:
\renewcommand{\fonte}[1]{
\ifx\hfuzz#1\hfuzz
    \caption*{\ABNTEXfontereduzida{\bfseries\nomefonte: Autoria própria (\the\year).}}
\else
    \caption*{\ABNTEXfontereduzida{\bfseries\nomefonte: {#1}.}} 
\fi
}


%% Compilação de índices utilizando makeindex (se habilitada)
\if@usemakeindex
  \immediate\write18{makeindex \jobname.idx}\relax%% Compilação do índice
  \immediate\write18{makeindex -s \jobname.ist -t \jobname.glg -o \jobname.gls \jobname.glo}\relax%% Compilação do glossário
  \immediate\write18{makeindex -s \jobname.ist -t \jobname.alg -o \jobname.acr \jobname.acn}\relax%% Compilação dos acrônimos
  \immediate\write18{makeindex -s \jobname.ist -t \jobname.alg2 -o \jobname.acr2 \jobname.acn2}\relax%% Compilação das siglas
  \immediate\write18{makeindex -s \jobname.ist -t \jobname.alg3 -o \jobname.acr3 \jobname.acn3}\relax%% Compilação das abreviaturas
  \immediate\write18{makeindex \jobname.nlo -s nomencl.ist -o \jobname.nls}\relax%% Compilação dos símbolos
\fi

%% Texto em maiúsculas
\newcommand{\allcaps}[1]{\MakeTextUppercase{#1}}

%% Texto sublinhado
\newcommand{\underln}[1]{$\underline{\text{#1}}$}

%% Seção secundária no sumário com a mesma formatação do título (negrito)
\renewcommand*{\l@section}[2]{%
  \l@chapapp{\ABNTEXsectionfont #1}{#2}{\cftsectionname}%
}

 \renewcommand{\cftdotsep}{0.8}
% Redefinição do título da \subsubsection para remover indentação
\RequirePackage{titlesec}
\RequirePackage[normalem]{ulem}%% \uline
\RequirePackage{tikz}%% Carrega o xcolor, usado no \colorlet abaixo

\titleformat{\subsubsection}
  [block]
  {\normalfont\normalsize}
  {\thesubsubsection}
  {1em}
  {\uline}%% Sublinha só o título, sem o número

\titlespacing*{\subsubsection}
  {0pt}                                   % sem indentação à esquerda
  {3.25ex plus 1ex minus .2ex}            % espaço acima
  {1.5ex plus .2ex}                       % espaço abaixo

%% As maiúsculas dos títulos também podem mudar o nome da cor em \textcolor{red}
\colorlet{RED}{red}

%% Cores dos códigos-fonte, criadas depois do xcolor para não gerar avisos
\definecolor{codigopalavra}{rgb}{0.5,0.1,0.5}%% Palavras-chave
\definecolor{codigotipo}{rgb}{0.58,0.34,0}%% Tipos
\definecolor{codigofuncao}{rgb}{0.75,0.1,0.15}%% Funções
\definecolor{codigonome}{rgb}{0,0.36,0.42}%% Variáveis e outros nomes
\definecolor{codigovalor}{rgb}{0.6,0.2,0.4}%% Números
\definecolor{codigotexto}{rgb}{0.15,0.42,0.15}%% Textos entre aspas
\definecolor{codigocomentario}{rgb}{0.42,0.42,0.42}%% Comentários
\definecolor{codigolinha}{rgb}{0.42,0.42,0.42}%% Números das linhas
\definecolor{codigomoldura}{rgb}{0.7,0.7,0.7}%% Moldura
