#pragma once

#include <cstdint>

namespace AlphaRay {

    enum class InputAction : uint8_t {
        Press,
        Release,
        Repeat
    };

    enum class MouseButton : uint8_t {
        Left,
        Right,
        Middle,
        Button4,
        Button5,
        Unknown
    };

    enum class KeyModifier : uint8_t {
        None   = 0,
        Shift  = 1 << 0,
        Ctrl   = 1 << 1,
        Alt    = 1 << 2,
        Super  = 1 << 3,
        Caps   = 1 << 4,
        NumPad = 1 << 5
    };

    inline KeyModifier operator|(KeyModifier lhs, KeyModifier rhs) {
        return static_cast<KeyModifier>(static_cast<uint8_t>(lhs) | static_cast<uint8_t>(rhs));
    }
    inline KeyModifier& operator|=(KeyModifier& lhs, KeyModifier rhs) {
        lhs = lhs | rhs;
        return lhs;
    }
    inline bool Any(KeyModifier mod, KeyModifier flag) {
        return (static_cast<uint8_t>(mod) & static_cast<uint8_t>(flag)) != 0;
    }

    enum class KeyCode : uint16_t {
        Unknown = 0,
        Space,
        Apostrophe,
        Comma,
        Minus,
        Period,
        Slash,
        Num0,
        Num1,
        Num2,
        Num3,
        Num4,
        Num5,
        Num6,
        Num7,
        Num8,
        Num9,
        Semicolon,
        Equal,
        A,
        B,
        C,
        D,
        E,
        F,
        G,
        H,
        I,
        J,
        K,
        L,
        M,
        N,
        O,
        P,
        Q,
        R,
        S,
        T,
        U,
        V,
        W,
        X,
        Y,
        Z,
        LeftBracket,
        Backslash,
        RightBracket,
        GraveAccent,
        Escape,
        Enter,
        Tab,
        Backspace,
        Insert,
        DeleteKey,
        Right,
        Left,
        Down,
        Up,
        PageUp,
        PageDown,
        Home,
        End,
        CapsLock,
        ScrollLock,
        NumLock,
        PrintScreen,
        Pause,
        F1,
        F2,
        F3,
        F4,
        F5,
        F6,
        F7,
        F8,
        F9,
        F10,
        F11,
        F12,
    };

    struct KeyEvent {
        KeyCode     key{KeyCode::Unknown};
        InputAction action{InputAction::Press};
        KeyModifier mods{KeyModifier::None};
    };

    struct MouseButtonEvent {
        MouseButton button{MouseButton::Unknown};
        InputAction action{InputAction::Press};
        KeyModifier mods{KeyModifier::None};
    };

    struct CursorPosEvent {
        double xpos{0.0};
        double ypos{0.0};
    };

    struct ScrollEvent {
        double xoffset{0.0};
        double yoffset{0.0};
    };

}// namespace AlphaRay
