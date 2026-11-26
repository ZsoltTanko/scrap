extension Themes {
    /// The look of Squint's default panel: the plain macOS window background and label colours, with the system blue
    /// as the accent. Code is coloured like Xcode's default themes.
    static let squint: [Theme] = [
        Theme(id: "squint-dark", family: "squint", name: "Squint", isDark: true,
              background: 0x1E1E1E, accent: 0x0091FF,
              colors: [.base: 0xDDDDDD, .comment: 0x6C7986, .keyword: 0xFC5FA3, .title: 0x67B7A4, .type: 0x5DD8FF, .builtin: 0xD0A8FF, .number: 0xD0BF69, .string: 0xFC6A5D, .subst: 0xDDDDDD, .attr: 0xBF8555, .variable: 0xDDDDDD, .operator: 0xDDDDDD, .punctuation: 0xDDDDDD, .deletion: 0xFF4245],
              italic: []),
        Theme(id: "squint-light", family: "squint", name: "Squint", isDark: false,
              background: 0xFFFFFF, accent: 0x0088FF,
              colors: [.base: 0x272727, .comment: 0x5D6C79, .keyword: 0x9B2393, .title: 0x326D74, .type: 0x0B4F79, .builtin: 0x3900A0, .number: 0x1C00CF, .string: 0xC41A16, .subst: 0x272727, .attr: 0x815F03, .variable: 0x272727, .operator: 0x272727, .punctuation: 0x272727, .deletion: 0xFF383C],
              italic: []),
    ]
}
