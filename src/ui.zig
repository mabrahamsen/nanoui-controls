//! The part of nanoui.ui shared by the controls. Keep the app's types
//! intact so a control and its caller can work on the same box or buffer.
//! Editing, animation and virtual rows have narrower interfaces of their own.
const ui = @import("nanoui").ui;

pub const Context = ui.Context;
pub const Div = ui.Div;
pub const div = ui.div;
pub const key = ui.key;
pub const keyInt = ui.keyInt;
pub const spacer = ui.spacer;
pub const scrollOffset = ui.scrollOffset;
pub const setScrollOffset = ui.setScrollOffset;

pub const Color = ui.Color;
pub const Theme = ui.Theme;
pub const Shadow = ui.Shadow;
pub const Style = ui.Style;
pub const Edges = ui.Edges;
pub const Length = ui.Length;
pub const Point = ui.Point;
pub const Rect = ui.Rect;
pub const Size = ui.Size;
pub const Canvas = ui.Canvas;
pub const canvas = ui.canvas;

pub const TextBuffer = ui.TextBuffer;
pub const TextFieldResult = ui.TextFieldResult;
pub const TextStyle = ui.TextStyle;
pub const Weight = ui.Weight;
pub const Span = ui.Span;
pub const text = ui.text;
pub const textf = ui.textf;
pub const richText = ui.richText;
pub const icon = ui.icon;
pub const measureIcon = ui.measureIcon;
pub const measureText = ui.measureText;

pub const Interaction = ui.Interaction;
pub const Shortcut = ui.Shortcut;
pub const keys = ui.keys;
pub const focusId = ui.focusId;
pub const TextOp = ui.TextOp;
pub const Command = ui.Command;
pub const A11yItem = ui.A11yItem;
pub const access = ui.access;

// The tests beside a control can put it next to an ordinary field.
pub const Tester = ui.Tester;
pub const testField = if (@import("builtin").is_test) ui.textField else void;
