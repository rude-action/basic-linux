# Sakura Linux: fcitx5 用の入力メソッド環境変数
#
# GUI ログイン (LightDM) では ~/.xinputrc (im-config) が fcitx5 を
# 自動起動・環境変数を設定するが、startx や他WM利用時の保険として
# ログインシェル側でも設定する。
if [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; then
    GTK_IM_MODULE=fcitx
    QT_IM_MODULE=fcitx
    XMODIFIERS=@im=fcitx
    SDL_IM_MODULE=fcitx
    GLFW_IM_MODULE=ibus
    export GTK_IM_MODULE QT_IM_MODULE XMODIFIERS SDL_IM_MODULE GLFW_IM_MODULE
fi
