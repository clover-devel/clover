/* Clover GNU/Linux - slideshow do Calamares (slideshowAPI 2)
 * Apresenta o projeto com clareza e cores: logo/wordmark novos do Clover,
 * cartões vetoriais (QML puro, sem imagens geradas por IA) e a fonte Zilla Slab
 * (OFL 1.1). Textos em inglês neutro por padrão; em pt-BR no instalador em pt.
 */
import QtQuick 2.5;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation
    property string localeName: Qt.locale().name
    property string cInk: "#102a2a"
    property string cMuted: "#456063"
    property string cCard: "#ffffff"
    property string cEmerald: "#12b174"
    property string cMint: "#55e2ad"
    property string cDeep: "#0c7464"
    property string cDark: "#0b5347"
    property string cSky: "#2f9bd6"
    property string cAmber: "#f2b134"
    property string cCoral: "#ef705d"
    property string cPurple: "#7b6cd9"
    property string cBorder: "#d6ebe4"

    property int pad: Math.max(18, Math.min(34, Math.round(presentation.height * 0.052)))
    property int titlePx: Math.max(18, Math.min(27, Math.round(presentation.height * 0.054)))
    property int bodyPx: Math.max(10, Math.min(14, Math.round(presentation.height * 0.026)))
    property int smallPx: Math.max(9, Math.min(12, Math.round(presentation.height * 0.022)))
    property int cardR: Math.max(10, Math.min(16, Math.round(presentation.height * 0.028)))
    property int contentW: Math.min(presentation.width * 0.88, 700)
    property string wordmarkSource: "clover-wordmark.png"
    property string logoSource: "clover-logo.png"

    function t(en, pt) {
        // Força a reavaliação dos bindings quando o idioma muda no Calamares.
        presentation.localeName;
        return presentation.localeName.toLowerCase().indexOf("pt") === 0 ? pt : en;
    }

    textColor: cInk
    titleColor: cDeep
    fontFamily: zillaRegular.name

    FontLoader { id: zillaRegular; source: "fonts/ZillaSlab-Regular.ttf" }
    FontLoader { id: zillaMedium; source: "fonts/ZillaSlab-Medium.ttf" }
    FontLoader { id: zillaSemiBold; source: "fonts/ZillaSlab-SemiBold.ttf" }
    FontLoader { id: zillaBold; source: "fonts/ZillaSlab-Bold.ttf" }
    FontLoader { id: zillaItalic; source: "fonts/ZillaSlab-Italic.ttf" }

    Timer {
        id: advanceTimer
        interval: 14000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    function onActivate() {
        localeName = Qt.locale().name;
        presentation.currentSlide = 0;
        advanceTimer.restart();
    }

    function onLeave() {
    }

    // --- 1. Capa: boas-vindas ao Clover ---
    Slide {
        x: 0; y: 0
        width: presentation.width; height: presentation.height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#f8fffc" }
                GradientStop { position: 0.55; color: "#e5fbf3" }
                GradientStop { position: 1.0; color: "#c9f4e5" }
            }
        }
        // Faixa multicolorida no topo (verde, azul, âmbar e coral)
        Row {
            width: parent.width; height: 8
            Rectangle { width: parent.width / 4; height: 8; color: "#12b174" }
            Rectangle { width: parent.width / 4; height: 8; color: "#2f9bd6" }
            Rectangle { width: parent.width / 4; height: 8; color: "#f2b134" }
            Rectangle { width: parent.width / 4; height: 8; color: "#ef705d" }
        }
        // Círculos decorativos vetoriais
        Rectangle {
            width: Math.max(170, parent.width * 0.34); height: width; radius: width / 2
            color: "#55e2ad"; opacity: 0.28
            x: parent.width - width * 0.72; y: -width * 0.42
        }
        Rectangle {
            width: Math.max(150, parent.width * 0.30); height: width; radius: width / 2
            color: "#2f9bd6"; opacity: 0.18
            x: -width * 0.48; y: parent.height - height * 0.55
        }
        Rectangle {
            width: Math.max(90, parent.width * 0.17); height: width; radius: width / 2
            color: "#f2b134"; opacity: 0.30
            x: parent.width * 0.08; y: parent.height * 0.13
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(parent.width * 0.88, 700)
            spacing: Math.max(10, parent.height * 0.022)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width * 0.82, 510)
                height: width * 0.293 + 32
                radius: 22
                color: "#ffffff"
                border.width: 1
                border.color: "#bfe9dc"
                Image {
                    id: wm1
                    anchors.centerIn: parent
                    width: parent.width - 44
                    height: width * 0.293
                    source: presentation.wordmarkSource
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("Simple, free, fun and built for the free hardware and software community.",
                        "Simples, livre, divertida e feita para a comunidade de hardware e software livre.")
                font.family: zillaSemiBold.name
                font.pixelSize: Math.max(13, Math.min(20, presentation.height * 0.036))
                color: presentation.cDeep
            }
            Flow {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                spacing: 8
                Rectangle {
                    width: chip1.implicitWidth + 24; height: 30; radius: 15
                    color: "#e8faf3"; border.width: 1; border.color: "#35bfa4"
                    Text { id: chip1; anchors.centerIn: parent; text: t("Devuan Excalibur", "Devuan Excalibur"); font.family: zillaSemiBold.name; font.pixelSize: Math.max(10, Math.min(13, presentation.height * 0.024)); color: presentation.cDeep }
                }
                Rectangle {
                    width: chip2.implicitWidth + 24; height: 30; radius: 15
                    color: "#e8f5fc"; border.width: 1; border.color: "#2f9bd6"
                    Text { id: chip2; anchors.centerIn: parent; text: "SysVinit"; font.family: zillaSemiBold.name; font.pixelSize: Math.max(10, Math.min(13, presentation.height * 0.024)); color: "#145a82" }
                }
                Rectangle {
                    width: chip3.implicitWidth + 24; height: 30; radius: 15
                    color: "#fff5df"; border.width: 1; border.color: "#f2b134"
                    Text { id: chip3; anchors.centerIn: parent; text: t("KDE Plasma 6", "KDE Plasma 6"); font.family: zillaSemiBold.name; font.pixelSize: Math.max(10, Math.min(13, presentation.height * 0.024)); color: "#7a5100" }
                }
                Rectangle {
                    width: chip4.implicitWidth + 24; height: 30; radius: 15
                    color: "#fdeeea"; border.width: 1; border.color: "#ef705d"
                    Text { id: chip4; anchors.centerIn: parent; text: t("100% offline", "100% offline"); font.family: zillaSemiBold.name; font.pixelSize: Math.max(10, Math.min(13, presentation.height * 0.024)); color: "#8a3427" }
                }
            }
        }
    }

    // --- 2. Base leve, init livre e privacidade ---
    Slide {
        x: 0; y: 0
        width: presentation.width; height: presentation.height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#f8fffc" }
                GradientStop { position: 1.0; color: "#e3f8f0" }
            }
        }
        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 7; color: "#12b174" }
        Rectangle {
            width: Math.max(180, parent.width * 0.32); height: width; radius: width / 2
            color: "#35bfa4"; opacity: 0.12
            x: parent.width - width * 0.62; y: -width * 0.4
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: presentation.contentW
            spacing: Math.max(8, parent.height * 0.018)
            Row {
                spacing: 9; anchors.horizontalCenter: parent.horizontalCenter
                Image { width: 34; height: 34; source: presentation.logoSource; fillMode: Image.PreserveAspectFit; smooth: true }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Clover GNU/Linux"; font.family: zillaBold.name; font.pixelSize: Math.max(13, Math.min(17, presentation.height * 0.030)); color: presentation.cDeep }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("Light, independent and in control", "Leve, independente e sob seu controle")
                font.family: zillaBold.name; font.pixelSize: presentation.titlePx; color: presentation.cInk
            }
            Rectangle {
                width: parent.width; height: Math.max(52, r2a.implicitHeight + 24); radius: presentation.cardR
                color: "#ffffff"; border.width: 1; border.color: "#c7ecdf"
                Rectangle { width: 6; height: parent.height; radius: 3; color: "#12b174" }
                Text { id: r2a; anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 14; anchors.topMargin: 11; anchors.bottomMargin: 11; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.bodyPx; color: presentation.cInk; text: t("SysVinit by default, simple and predictable boot. runit is optional with clover-init.", "SysVinit por padrão, com boot simples e previsível. runit é opcional com clover-init.") }
            }
            Rectangle {
                width: parent.width; height: Math.max(52, r2b.implicitHeight + 24); radius: presentation.cardR
                color: "#ffffff"; border.width: 1; border.color: "#c7e4f2"
                Rectangle { width: 6; height: parent.height; radius: 3; color: "#2f9bd6" }
                Text { id: r2b; anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 14; anchors.topMargin: 11; anchors.bottomMargin: 11; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.bodyPx; color: presentation.cInk; text: t("zram with lz4 at 75% of RAM and low-RAM tuning: more swap and no disk wear on old PCs.", "zram com lz4 em 75% da RAM e ajustes para pouca RAM: mais swap e sem desgastar o disco em PCs antigos.") }
            }
            Rectangle {
                width: parent.width; height: Math.max(52, r2c.implicitHeight + 24); radius: presentation.cardR
                color: "#ffffff"; border.width: 1; border.color: "#f6dfae"
                Rectangle { width: 6; height: parent.height; radius: 3; color: "#f2b134" }
                Text { id: r2c; anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 14; anchors.topMargin: 11; anchors.bottomMargin: 11; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.bodyPx; color: presentation.cInk; text: t("No systemd, no snap, no telemetry and no hidden dependencies. The signed repository is ready.", "Sem systemd, sem snap, sem telemetria e sem dependências escondidas. O repositório assinado já está pronto.") }
            }
        }
    }

    // --- 3. Desktop e identidade visual ---
    Slide {
        x: 0; y: 0
        width: presentation.width; height: presentation.height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#f7fcff" }
                GradientStop { position: 1.0; color: "#e4f5fb" }
            }
        }
        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 7; color: "#2f9bd6" }
        Rectangle {
            width: Math.max(160, parent.width * 0.28); height: width; radius: width / 2
            color: "#55e2ad"; opacity: 0.22
            x: parent.width - width * 0.55; y: -width * 0.42
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: presentation.contentW
            spacing: Math.max(8, parent.height * 0.018)
            Row {
                spacing: 9; anchors.horizontalCenter: parent.horizontalCenter
                Image { width: 34; height: 34; source: presentation.logoSource; fillMode: Image.PreserveAspectFit; smooth: true }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Clover GNU/Linux"; font.family: zillaBold.name; font.pixelSize: Math.max(13, Math.min(17, presentation.height * 0.030)); color: presentation.cDeep }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("A colorful desktop, ready to use", "Um desktop colorido e pronto para usar")
                font.family: zillaBold.name; font.pixelSize: presentation.titlePx; color: presentation.cInk
            }
            Row {
                width: parent.width
                spacing: Math.max(12, parent.width * 0.03)
                // Texto e recursos do desktop
                Column {
                    width: parent.width * 0.55
                    spacing: 9
                    Row {
                        spacing: 8; width: parent.width
                        Rectangle { width: 10; height: 10; radius: 5; color: "#12b174"; anchors.verticalCenter: parent.verticalCenter }
                        Text { width: parent.width - 18; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.bodyPx; color: presentation.cInk; text: t("KDE Plasma 6 on X11 with the Clover Fluent look (light and dark), Kvantum, Aurorae and CloverFluent icons.", "KDE Plasma 6 em X11 com o visual Clover Fluent (claro e escuro), Kvantum, Aurorae e ícones CloverFluent.") }
                    }
                    Row {
                        spacing: 8; width: parent.width
                        Rectangle { width: 10; height: 10; radius: 5; color: "#2f9bd6"; anchors.verticalCenter: parent.verticalCenter }
                        Text { width: parent.width - 18; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.bodyPx; color: presentation.cInk; text: t("Yogurt: one package manager for APT, Flatpak, Homebrew and AM, with profiles and dry-run.", "Yogurt: um só gerenciador para APT, Flatpak, Homebrew e AM, com perfis e --dry-run.") }
                    }
                    Row {
                        spacing: 8; width: parent.width
                        Rectangle { width: 10; height: 10; radius: 5; color: "#f2b134"; anchors.verticalCenter: parent.verticalCenter }
                        Text { width: parent.width - 18; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.bodyPx; color: presentation.cInk; text: t("Sucuri: apps, drivers, themes, updates and settings in one window, always showing the command first.", "Sucuri: apps, drivers, temas, atualizações e ajustes em uma janela, sempre mostrando o comando antes.") }
                    }
                }
                // Mini janela vetorial desenhada em QML
                Rectangle {
                    width: parent.width * 0.40
                    height: Math.min(190, parent.width * 0.30)
                    radius: 14
                    color: "#0c7464"
                    border.width: 2; border.color: "#ffffff"
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#0c7464" }
                        GradientStop { position: 0.55; color: "#12b174" }
                        GradientStop { position: 1.0; color: "#55e2ad" }
                    }
                    Rectangle {
                        x: 12; y: 10; width: parent.width - 24; height: 18; radius: 6; color: "#ffffff"; opacity: 0.22
                    }
                    Row {
                        x: 16; y: 15; spacing: 5
                        Rectangle { width: 8; height: 8; radius: 4; color: "#ef705d" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#f2b134" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#55e2ad" }
                    }
                    Rectangle {
                        x: 14; y: 38; width: parent.width - 28; height: parent.height - 52; radius: 9
                        color: "#ffffff"; opacity: 0.92
                    }
                    Column {
                        x: 28; y: 50; spacing: 7; width: parent.width - 56
                        Rectangle { width: parent.width * 0.62; height: 9; radius: 4; color: "#0c7464" }
                        Rectangle { width: parent.width * 0.88; height: 7; radius: 3; color: "#bfe9dc" }
                        Rectangle { width: parent.width * 0.74; height: 7; radius: 3; color: "#bfe9dc" }
                        Row {
                            spacing: 6
                            Rectangle { width: 30; height: 22; radius: 6; color: "#12b174" }
                            Rectangle { width: 30; height: 22; radius: 6; color: "#2f9bd6" }
                            Rectangle { width: 30; height: 22; radius: 6; color: "#f2b134" }
                        }
                    }
                }
            }
        }
    }

    // --- 4. Ferramentas do dia a dia ---
    Slide {
        x: 0; y: 0
        width: presentation.width; height: presentation.height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#fffdf7" }
                GradientStop { position: 1.0; color: "#f0fbf6" }
            }
        }
        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 7; color: "#f2b134" }
        Rectangle {
            width: Math.max(150, parent.width * 0.26); height: width; radius: width / 2
            color: "#f2b134"; opacity: 0.16
            x: -width * 0.42; y: parent.height - height * 0.62
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: presentation.contentW
            spacing: Math.max(7, parent.height * 0.014)
            Row {
                spacing: 9; anchors.horizontalCenter: parent.horizontalCenter
                Image { width: 34; height: 34; source: presentation.logoSource; fillMode: Image.PreserveAspectFit; smooth: true }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Clover GNU/Linux"; font.family: zillaBold.name; font.pixelSize: Math.max(13, Math.min(17, presentation.height * 0.030)); color: presentation.cDeep }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("Tools that help you every day", "Ferramentas que ajudam todos os dias")
                font.family: zillaBold.name; font.pixelSize: presentation.titlePx; color: presentation.cInk
            }
            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                columns: 2
                columnSpacing: 10; rowSpacing: 10
                width: parent.width
                // Cada cartão ocupa metade da largura menos o espaçamento
                property real cardW: (parent.width - 10) / 2
                Rectangle {
                    width: parent.cardW; height: Math.max(72, t4a.implicitHeight + 40); radius: 12
                    color: "#ffffff"; border.width: 1; border.color: "#c7ecdf"
                    Row {
                        anchors.fill: parent; anchors.margins: 11; spacing: 9
                        Rectangle { width: 30; height: 30; radius: 9; color: "#12b174"; Text { anchors.centerIn: parent; text: "S"; color: "#ffffff"; font.family: zillaBold.name; font.pixelSize: 15 } }
                        Text { id: t4a; width: parent.width - 39; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.smallPx; color: presentation.cInk; textFormat: Text.RichText; text: t("<b>Sucuri</b>: drivers, themes, updates and settings with the command visible before each action.", "<b>Sucuri</b>: drivers, temas, atualizações e ajustes com o comando visível antes de cada ação.") }
                    }
                }
                Rectangle {
                    width: parent.cardW; height: Math.max(72, t4b.implicitHeight + 40); radius: 12
                    color: "#ffffff"; border.width: 1; border.color: "#c7e4f2"
                    Row {
                        anchors.fill: parent; anchors.margins: 11; spacing: 9
                        Rectangle { width: 30; height: 30; radius: 9; color: "#2f9bd6"; Text { anchors.centerIn: parent; text: "Y"; color: "#ffffff"; font.family: zillaBold.name; font.pixelSize: 15 } }
                        Text { id: t4b; width: parent.width - 39; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.smallPx; color: presentation.cInk; textFormat: Text.RichText; text: t("<b>Yogurt</b>: packages and profiles for study, office, development, music and gaming.", "<b>Yogurt</b>: pacotes e perfis para estudo, escritório, desenvolvimento, música e jogos.") }
                    }
                }
                Rectangle {
                    width: parent.cardW; height: Math.max(72, t4c.implicitHeight + 40); radius: 12
                    color: "#ffffff"; border.width: 1; border.color: "#f6dfae"
                    Row {
                        anchors.fill: parent; anchors.margins: 11; spacing: 9
                        Rectangle { width: 30; height: 30; radius: 9; color: "#f2b134"; Text { anchors.centerIn: parent; text: "♪"; color: "#ffffff"; font.family: zillaBold.name; font.pixelSize: 15 } }
                        Text { id: t4c; width: parent.width - 39; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.smallPx; color: presentation.cInk; textFormat: Text.RichText; text: t("<b>Clover Sound</b>: outputs, microphone, equalizer and noise reduction in PipeWire.", "<b>Clover Sound</b>: saídas, microfone, equalizador e redução de ruído no PipeWire.") }
                    }
                }
                Rectangle {
                    width: parent.cardW; height: Math.max(72, t4d.implicitHeight + 40); radius: 12
                    color: "#ffffff"; border.width: 1; border.color: "#f5cdc5"
                    Row {
                        anchors.fill: parent; anchors.margins: 11; spacing: 9
                        Rectangle { width: 30; height: 30; radius: 9; color: "#ef705d"; Text { anchors.centerIn: parent; text: "✓"; color: "#ffffff"; font.family: zillaBold.name; font.pixelSize: 15 } }
                        Text { id: t4d; width: parent.width - 39; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.smallPx; color: presentation.cInk; textFormat: Text.RichText; text: t("<b>Care</b>: Clover Help, Rescue, Services, Doctor, Backup and Snapshots work offline.", "<b>Cuidado</b>: Ajuda, Recuperação, Serviços, Diagnóstico, Backup e Snapshot funcionam offline.") }
                    }
                }
            }
        }
    }

    // --- 5. Dicas para o primeiro boot ---
    Slide {
        x: 0; y: 0
        width: presentation.width; height: presentation.height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#fafdff" }
                GradientStop { position: 1.0; color: "#e8f7f2" }
            }
        }
        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 7; color: "#ef705d" }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: presentation.contentW
            spacing: Math.max(7, parent.height * 0.016)
            Row {
                spacing: 9; anchors.horizontalCenter: parent.horizontalCenter
                Image { width: 34; height: 34; source: presentation.logoSource; fillMode: Image.PreserveAspectFit; smooth: true }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Clover GNU/Linux"; font.family: zillaBold.name; font.pixelSize: Math.max(13, Math.min(17, presentation.height * 0.030)); color: presentation.cDeep }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("First boot: useful commands", "Primeiro boot: comandos úteis")
                font.family: zillaBold.name; font.pixelSize: presentation.titlePx; color: presentation.cInk
            }
            // Terminal vetorial com os comandos essenciais
            Rectangle {
                width: parent.width; height: Math.max(130, term.implicitHeight + 44); radius: 14
                color: "#102a2a"; border.width: 1; border.color: "#1d4a45"
                Row { x: 14; y: 12; spacing: 5
                    Rectangle { width: 9; height: 9; radius: 4.5; color: "#ef705d" }
                    Rectangle { width: 9; height: 9; radius: 4.5; color: "#f2b134" }
                    Rectangle { width: 9; height: 9; radius: 4.5; color: "#55e2ad" }
                }
                Text {
                    id: term
                    x: 16; y: 34; width: parent.width - 32
                    wrapMode: Text.WordWrap
                    font.family: "JetBrains Mono"; font.pixelSize: presentation.smallPx + 1
                    color: "#d7f8ee"
                    text: "$ yogurt search app   •   yogurt install app\n$ yogurt update && yogurt upgrade\n$ clover-migrate --check   •   clover-doctor --text\n$ clover-init status   •   clover-backup"
                }
            }
            Row {
                width: parent.width; spacing: 10
                Rectangle {
                    width: (parent.width - 10) / 2; height: Math.max(56, tipA.implicitHeight + 22); radius: 12
                    color: "#e8faf3"; border.width: 1; border.color: "#9fe4cf"
                    Text { id: tipA; anchors.fill: parent; anchors.margins: 11; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.smallPx; color: presentation.cInk; text: t("Clover Help is on the desktop and Start menu, with offline guides for daily tasks.", "A Ajuda do Clover está na área de trabalho e no menu Iniciar, com guias offline para o dia a dia.") }
                }
                Rectangle {
                    width: (parent.width - 10) / 2; height: Math.max(56, tipB.implicitHeight + 22); radius: 12
                    color: "#fdeeea"; border.width: 1; border.color: "#f3b6aa"
                    Text { id: tipB; anchors.fill: parent; anchors.margins: 11; wrapMode: Text.WordWrap; font.family: zillaRegular.name; font.pixelSize: presentation.smallPx; color: presentation.cInk; text: t("Use Sucuri for drivers, themes and updates; clover-migrate updates without reinstalling.", "Use a Sucuri para drivers, temas e atualizações; o clover-migrate atualiza sem reinstalar.") }
                }
            }
        }
    }

    // --- 6. Fechamento ---
    Slide {
        x: 0; y: 0
        width: presentation.width; height: presentation.height
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#073b35" }
                GradientStop { position: 0.55; color: "#0c7464" }
                GradientStop { position: 1.0; color: "#12b174" }
            }
        }
        Rectangle {
            width: Math.max(190, parent.width * 0.36); height: width; radius: width / 2
            color: "#55e2ad"; opacity: 0.22
            x: parent.width - width * 0.62; y: -width * 0.42
        }
        Rectangle {
            width: Math.max(170, parent.width * 0.30); height: width; radius: width / 2
            color: "#2f9bd6"; opacity: 0.22
            x: -width * 0.45; y: parent.height - height * 0.55
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(parent.width * 0.88, 660)
            spacing: Math.max(10, parent.height * 0.022)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width * 0.80, 490)
                height: width * 0.293 + 32
                radius: 22
                color: "#ffffff"
                Image {
                    id: wm2
                    anchors.centerIn: parent
                    width: parent.width - 44
                    height: width * 0.293
                    source: presentation.wordmarkSource
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("Welcome to Clover GNU/Linux 27.01", "Bem-vindo ao Clover GNU/Linux 27.01")
                font.family: zillaBold.name; font.pixelSize: Math.max(18, Math.min(26, presentation.height * 0.050)); color: "#ffffff"
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: t("Thank you for choosing freedom. Reboot and enjoy Clover!", "Obrigado por escolher a liberdade. Reinicie e aproveite o Clover!")
                font.family: zillaItalic.name; font.italic: true; font.pixelSize: Math.max(13, Math.min(19, presentation.height * 0.034)); color: "#d7f8ee"
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: "github.com/clover-devel/clover   •   clover-devel.github.io/site"
                font.family: zillaMedium.name; font.pixelSize: Math.max(10, Math.min(13, presentation.height * 0.024)); color: "#a9ead9"
            }
        }
    }
}
