#include <QAbstractButton>
#include <QAbstractItemModel>
#include <QApplication>
#include <QColor>
#include <QComboBox>
#include <QEvent>
#include <QGraphicsEffect>
#include <QIcon>
#include <QImage>
#include <QLineEdit>
#include <QListWidget>
#include <QListWidgetItem>
#include <QModelIndex>
#include <QPainter>
#include <QPalette>
#include <QPixmap>
#include <QProxyStyle>
#include <QScrollBar>
#include <QStylePlugin>
#include <QTransform>
#include <QWidget>

#include <algorithm>
#include <cmath>

namespace {

constexpr int kRecoloredRole = Qt::UserRole + 777;

QImage recolorImage(const QImage &src) {
    if (src.isNull())
        return src;
    QImage img = src.convertToFormat(QImage::Format_ARGB32);
    const int w = img.width();
    const int h = img.height();
    for (int y = 0; y < h; ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < w; ++x) {
            const QRgb px = line[x];
            const int a = qAlpha(px);
            if (a == 0)
                continue;
            const int r = qRed(px);
            const int g = qGreen(px);
            const int b = qBlue(px);

            if (std::max({r, g, b}) >= 170) {
                continue;
            } else if (b > r + 35 && b > g + 35) {
                // Dark navy (#000080) -> KiCad One Dark Blue (#61afef)
                line[x] = qRgba(97, 175, 239, a);
            } else if (r > b + 35 && r > g + 35) {
                // Dark maroon (#800000) -> KiCad One Dark Red (#e06c75)
                line[x] = qRgba(224, 108, 117, a);
            } else if (g > r + 35 && g > b + 35) {
                // Dark green -> KiCad One Dark Green (#98c379)
                line[x] = qRgba(152, 195, 121, a);
            } else if (b > r + 30 && g > r + 30) {
                // Dark cyan/teal -> KiCad One Dark Cyan (#56b6c2)
                line[x] = qRgba(86, 182, 194, a);
            } else if (r > g + 30 && b > g + 30) {
                // Dark purple/magenta -> KiCad One Dark Purple (#c678dd)
                line[x] = qRgba(198, 120, 221, a);
            } else if (r < 120 && g < 120 && b < 120) {
                // Black / dark-gray -> Tokyo Night foreground (#c0caf5)
                line[x] = qRgba(192, 202, 245, a);
            }
        }
    }
    return img;
}

QIcon recolorDarkIcon(const QIcon &icon) {
    if (icon.isNull())
        return icon;
    QList<QSize> sizes = icon.availableSizes();
    if (sizes.isEmpty())
        sizes.append(QSize(64, 64));

    QIcon out;
    for (const QSize &sz : sizes) {
        const QPixmap pm = icon.pixmap(sz);
        if (pm.isNull())
            continue;
        QImage recolored = recolorImage(pm.toImage());
        QPixmap outPm = QPixmap::fromImage(recolored);
        outPm.setDevicePixelRatio(pm.devicePixelRatio());
        out.addPixmap(outPm);
    }
    return out.isNull() ? icon : out;
}

class SchematicDarkEffect final : public QGraphicsEffect {
public:
    explicit SchematicDarkEffect(QObject *parent = nullptr) : QGraphicsEffect(parent) {}

protected:
    void draw(QPainter *painter) override {
        QPoint offset;
        QPixmap pm = sourcePixmap(Qt::DeviceCoordinates, &offset, QGraphicsEffect::NoPad);
        if (pm.isNull())
            return;

        QImage img = pm.toImage().convertToFormat(QImage::Format_ARGB32);
        const int w = img.width();
        const int h = img.height();
        if (w <= 0 || h <= 0)
            return;

        // Detect light canvas background from corners
        const int cx[4] = {
            std::min(1, w - 1),
            std::max(0, w - 2),
            std::min(1, w - 1),
            std::max(0, w - 2),
        };
        const int cy[4] = {
            std::min(1, h - 1),
            std::min(1, h - 1),
            std::max(0, h - 2),
            std::max(0, h - 2),
        };

        bool foundLight = false;
        int bestSum = -1;
        int bgR = 255, bgG = 255, bgB = 255;
        for (int i = 0; i < 4; ++i) {
            const QRgb c = img.pixel(cx[i], cy[i]);
            const int r = qRed(c);
            const int g = qGreen(c);
            const int b = qBlue(c);
            if (std::min({r, g, b}) >= 160) {
                const int sum = r + g + b;
                if (sum > bestSum) {
                    bestSum = sum;
                    bgR = r;
                    bgG = g;
                    bgB = b;
                    foundLight = true;
                }
            }
        }

        if (!foundLight) {
            const QTransform saved = painter->worldTransform();
            painter->setWorldTransform(QTransform());
            painter->drawImage(offset, img);
            painter->setWorldTransform(saved);
            return;
        }

        // Target KiCad onedark-pro-darker background (#23272e)
        constexpr int kBgR = 35;
        constexpr int kBgG = 39;
        constexpr int kBgB = 46;
        const int safeBgR = std::max(1, bgR);
        const int safeBgG = std::max(1, bgG);
        const int safeBgB = std::max(1, bgB);

        for (int y = 0; y < h; ++y) {
            QRgb *line = reinterpret_cast<QRgb *>(img.scanLine(y));
            for (int x = 0; x < w; ++x) {
                const QRgb px = line[x];
                const int a = qAlpha(px);
                if (a == 0)
                    continue;
                const int r = qRed(px);
                const int g = qGreen(px);
                const int b = qBlue(px);

                if (r == bgR && g == bgG && b == bgB) {
                    line[x] = qRgba(kBgR, kBgG, kBgB, a);
                    continue;
                }

                const int dr = std::clamp((bgR - r) * 255 / safeBgR, 0, 255);
                const int dg = std::clamp((bgG - g) * 255 / safeBgG, 0, 255);
                const int db = std::clamp((bgB - b) * 255 / safeBgB, 0, 255);
                const int ink = std::max({dr, dg, db});

                if (ink <= 3) {
                    line[x] = qRgba(kBgR, kBgG, kBgB, a);
                    continue;
                }

                const int chroma = ink - std::min({dr, dg, db});
                // Default target: KiCad One Dark foreground (#abb2bf)
                int tr = 171, tg = 178, tb = 191;

                if (chroma >= std::max(14, ink / 5)) {
                    const int tol = std::max(28, ink / 3);
                    if (db <= dr && db <= dg && std::abs(dr - dg) <= tol) {
                        // Blue ink -> #61afef
                        tr = 97; tg = 175; tb = 239;
                    } else if (dr <= dg && dr <= db && std::abs(dg - db) <= tol) {
                        // Red/maroon ink -> #e06c75
                        tr = 224; tg = 108; tb = 117;
                    } else if (dg <= dr && dg <= db && std::abs(dr - db) <= tol) {
                        // Green ink -> #98c379
                        tr = 152; tg = 195; tb = 121;
                    } else if (db >= dr && db >= dg) {
                        // Yellow/orange ink -> #e5c07b
                        tr = 229; tg = 192; tb = 123;
                    } else if (dg >= dr && dg >= db) {
                        // Purple/magenta ink -> #c678dd
                        tr = 198; tg = 120; tb = 221;
                    } else {
                        // Cyan/teal ink -> #56b6c2
                        tr = 86; tg = 182; tb = 194;
                    }
                }

                const int outR = kBgR + (tr - kBgR) * ink / 255;
                const int outG = kBgG + (tg - kBgG) * ink / 255;
                const int outB = kBgB + (tb - kBgB) * ink / 255;
                line[x] = qRgba(outR, outG, outB, a);
            }
        }

        const QTransform saved = painter->worldTransform();
        painter->setWorldTransform(QTransform());
        painter->drawImage(offset, img);
        painter->setWorldTransform(saved);
    }
};

}  // namespace

class QucsTokyoNightStyle final : public QProxyStyle {
    Q_OBJECT
public:
    QucsTokyoNightStyle() : QProxyStyle(QStringLiteral("Fusion")) {
        ensureAppFilter(qApp);
    }

    void polish(QApplication *app) override {
        QProxyStyle::polish(app);
        ensureAppFilter(app);
    }

    void polish(QPalette &pal) override {
        QProxyStyle::polish(pal);
        const QColor winBg(0x24, 0x28, 0x3b);
        const QColor baseBg(0x1d, 0x20, 0x2f);
        const QColor fg(0xc0, 0xca, 0xf5);
        const QColor btnBg(0x2f, 0x35, 0x4d);
        const QColor accent(0x52, 0x8b, 0xff);
        const QColor linkCol(0x7a, 0xa2, 0xf7);
        const QColor muted(0x56, 0x5f, 0x89);
        const QColor white(0xff, 0xff, 0xff);

        pal.setColor(QPalette::Window, winBg);
        pal.setColor(QPalette::WindowText, fg);
        pal.setColor(QPalette::Base, baseBg);
        pal.setColor(QPalette::AlternateBase, winBg);
        pal.setColor(QPalette::ToolTipBase, baseBg);
        pal.setColor(QPalette::ToolTipText, fg);
        pal.setColor(QPalette::Text, fg);
        pal.setColor(QPalette::Button, btnBg);
        pal.setColor(QPalette::ButtonText, fg);
        pal.setColor(QPalette::BrightText, white);
        pal.setColor(QPalette::Link, linkCol);
        pal.setColor(QPalette::Highlight, accent);
        pal.setColor(QPalette::HighlightedText, white);
        pal.setColor(QPalette::PlaceholderText, muted);

        pal.setColor(QPalette::Disabled, QPalette::Text, muted);
        pal.setColor(QPalette::Disabled, QPalette::WindowText, muted);
        pal.setColor(QPalette::Disabled, QPalette::ButtonText, muted);
    }

    void polish(QWidget *w) override {
        QProxyStyle::polish(w);
        if (auto *lw = qobject_cast<QListWidget *>(w))
            fixWhiteListWidget(lw);
        attachSchematicDarkEffect(w);
    }

protected:
    bool eventFilter(QObject *obj, QEvent *ev) override {
        switch (ev->type()) {
        case QEvent::StyleChange:
            if (auto *lw = qobject_cast<QListWidget *>(obj))
                fixWhiteListWidget(lw);
            break;
        case QEvent::Polish:
        case QEvent::Show:
            if (auto *lw = qobject_cast<QListWidget *>(obj))
                fixWhiteListWidget(lw);
            if (auto *w = qobject_cast<QWidget *>(obj))
                attachSchematicDarkEffect(w);
            break;
        default:
            break;
        }
        return QProxyStyle::eventFilter(obj, ev);
    }

private:
    bool m_filterInstalled = false;

    void ensureAppFilter(QApplication *app) {
        if (app && !m_filterInstalled) {
            app->installEventFilter(this);
            m_filterInstalled = true;
        }
    }

    static bool hasWhiteBackgroundRule(const QString &qss) {
        if (qss.isEmpty())
            return false;
        const QString lower = qss.toLower();
        return lower.contains(QStringLiteral("background: white")) ||
               lower.contains(QStringLiteral("background:white")) ||
               lower.contains(QStringLiteral("background-color: white")) ||
               lower.contains(QStringLiteral("background-color:white"));
    }

    void attachSchematicDarkEffect(QWidget *w) {
        if (!w)
            return;
        if (QWidget *parent = w->parentWidget()) {
            if (parent->inherits("Schematic")) {
                if (qobject_cast<QScrollBar *>(w) ||
                    qobject_cast<QLineEdit *>(w) ||
                    qobject_cast<QAbstractButton *>(w) ||
                    qobject_cast<QComboBox *>(w)) {
                    return;
                }
                if (!w->graphicsEffect() && !w->property("_qtn_dark_canvas").toBool()) {
                    w->setProperty("_qtn_dark_canvas", true);
                    w->setGraphicsEffect(new SchematicDarkEffect(w));
                }
            }
        }
        if (w->inherits("Schematic")) {
            const auto children = w->findChildren<QWidget *>(Qt::FindDirectChildrenOnly);
            for (QWidget *child : children)
                attachSchematicDarkEffect(child);
        }
    }

    void recolorListItems(QListWidget *lw, int first, int last) {
        if (!lw || lw->property("_qtn_recoloring").toBool())
            return;
        const int maxRow = lw->count() - 1;
        if (maxRow < 0)
            return;
        first = std::max(0, first);
        last = std::min(maxRow, last);
        if (first > last)
            return;

        lw->setProperty("_qtn_recoloring", true);
        for (int row = first; row <= last; ++row) {
            QListWidgetItem *item = lw->item(row);
            if (!item || item->data(kRecoloredRole).toBool())
                continue;
            const QIcon ic = item->icon();
            item->setData(kRecoloredRole, true);
            if (!ic.isNull())
                item->setIcon(recolorDarkIcon(ic));
        }
        lw->setProperty("_qtn_recoloring", false);
    }

    void fixWhiteListWidget(QListWidget *lw) {
        if (!lw || lw->property("_qtn_fixing").toBool())
            return;

        if (hasWhiteBackgroundRule(lw->styleSheet())) {
            lw->setProperty("_qtn_fixing", true);
            lw->setStyleSheet(QStringLiteral(
                "QListWidget {"
                "  background-color: #1d202f;"
                "  color: #c0caf5;"
                "  outline: none;"
                "  padding: 2px;"
                "  margin: 0px;"
                "  border: 1px solid #373c56;"
                "}"
                "QListWidget::item {"
                "  position: relative;"
                "  margin: 1px 3px;"
                "  border: 1px solid transparent;"
                "  border-radius: 4px;"
                "  outline: none;"
                "  background-color: transparent;"
                "  color: #c0caf5;"
                "}"
                "QListWidget::item:hover {"
                "  background-color: #2f354d;"
                "  color: #ffffff;"
                "}"
                "QListWidget::item:selected,"
                "QListWidget::item:selected:focus {"
                "  background-color: rgba(82, 139, 255, 0.35);"
                "  border: 1px solid #7aa2f7;"
                "  color: #ffffff;"
                "}"
                "QListWidget::item:selected:!focus {"
                "  background-color: rgba(82, 139, 255, 0.22);"
                "  border: 1px solid #565f89;"
                "  color: #c0caf5;"
                "}"));
            lw->setProperty("_qtn_fixed", true);
            lw->setProperty("_qtn_fixing", false);
        }

        if (lw->property("_qtn_fixed").toBool()) {
            recolorListItems(lw, 0, lw->count() - 1);
            if (!lw->property("_qtn_connected").toBool() && lw->model()) {
                lw->setProperty("_qtn_connected", true);
                QObject::connect(
                    lw->model(), &QAbstractItemModel::rowsInserted, lw,
                    [this, lw](const QModelIndex &, int first, int last) {
                        recolorListItems(lw, first, last);
                    });
                QObject::connect(
                    lw->model(), &QAbstractItemModel::modelReset, lw,
                    [this, lw]() {
                        recolorListItems(lw, 0, lw->count() - 1);
                    });
            }
        }
    }
};

class QucsTokyoNightStylePlugin final : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "qucs-tokyonight-style.json")
public:
    QStyle *create(const QString &key) override {
        if (key.compare(QStringLiteral("QucsTokyoNight"), Qt::CaseInsensitive) == 0)
            return new QucsTokyoNightStyle();
        return nullptr;
    }
};

#include "qucs-tokyonight-style.moc"
