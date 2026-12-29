// SPDX-License-Identifier: Apache-2.0
// The commands and options of dgc.
import Diagrams

private let messages = OptionSpecification(
    "--diagnostics", value: "format", choices: ["human", "json"],
    "Messages on standard error: text or one JSON object per line. Default: human.")
private let output = OptionSpecification("--output", aliases: ["-o"], value: "file", "Write here instead of standard output.")
private let language = OptionSpecification("--language", value: "id", "Language of the source. Default: from the file name.")
private let look = OptionSpecification(
    "--look", value: "name", choices: ["normal", "notebook"], "Exact lines, or wavering ones as in a notebook. Default: normal.")
private let theme = OptionSpecification("--theme", value: "name", "Colour theme, such as editorial or midnight.")
private let data = OptionSpecification("--data", value: "file", "The rows, as JSON.")
private let context = OptionSpecification("--context", value: "file", "Units, orders and other facts about the data, as JSON.")
private let additive = OptionSpecification("--additive", value: "answer", choices: ["yes", "no"], "Whether the values may be added up.")
private let rounding = OptionSpecification("--allow-rounding", value: "path,...", "Fields whose numbers may lose digits.")
private let drawing = [
    OptionSpecification("--format", value: "format", choices: ["pdf", "svg", "png"],
                        "Format of the drawing. Default: the extension of --output, or pdf."),
    OptionSpecification("--embed-source", "SVG: put the source, with all of its data, into the drawing."),
    output,
]

let contract = CommandLineContract(
    name: "dgc", aliases: ["diagram-engine"], version: diagramEngineVersion,
    summary: "draws diagrams and turns data into charts",
    commands: [
        CommandSpecification(
            "render", "Draw a diagram as PDF, SVG or PNG.", operand: "file",
            options: [
                language,
                OptionSpecification("--appearance", value: "name", choices: ["light", "dark"], "Background. Default: light."),
                look,
            ] + drawing + [messages],
            discussion: "Reads Mermaid, PlantUML, Graphviz, Vega-Lite and the other languages that capabilities lists, and diagram "
                + "documents. - reads standard input and needs --language."),
        CommandSpecification(
            "check", "Report every problem of a diagram and write nothing else.", operand: "file",
            options: [language, messages],
            discussion: """
                Draws the diagram and drops the drawing. A diagram document is checked without a renderer too, and a note
                says that it wasn't drawn. Exit status 1 means that there are problems.
                """),
        CommandSpecification(
            "types", "List the diagram types of the catalogue.", operand: "text", operandIsOptional: true,
            options: [OptionSpecification("--json", "As JSON, with purpose, other names and engines."), output, messages],
            discussion: "With a text only the types that have all of its words in their name or purpose, such as types \"stacked column\"."),
        CommandSpecification(
            "document", "Write the example of a diagram type as a diagram document, to start from.", operand: "type",
            options: [
                theme, OptionSpecification("--profile", value: "name", "diagram-rounded-v1 or the classic diagram-v1."), look, output, messages,
            ]),
        CommandSpecification(
            "select", "Tell which diagram types fit a dataset; starts no renderer.",
            options: [
                data, context, additive,
                OptionSpecification("--profile", value: "type,...", "Only these diagram types."),
                rounding, messages,
            ],
            discussion: "Needs --data."),
        CommandSpecification(
            "project", "Turn data into a chart, or into the source for an engine.", operand: "type|document",
            options: [
                OptionSpecification("--engine", value: "id", "The engine that draws. A document chooses one itself."),
                data, context, OptionSpecification("--parameters", value: "file", "Options of the diagram type, as JSON."),
                theme, OptionSpecification("--profile", value: "name", "diagram-rounded-v1 or the classic diagram-v1."), look, additive, rounding,
                OptionSpecification("--source-only", "Write the engine's source instead of a drawing."),
            ] + drawing + [messages],
            discussion: """
                A document is a .json file or -, and contains what the options from --data to --allow-rounding say. A type
                needs --engine; without --data its example is drawn.
                """),
        CommandSpecification(
            "source", "Write the source that an SVG carries.", operand: "drawing.svg", options: [output, messages]),
        CommandSpecification(
            "capabilities", "List the languages and what draws them here.",
            options: [OptionSpecification("--json", "As JSON, together with commands, options and exit statuses.")]),
        CommandSpecification(
            "completions", "Write the completions for a shell.", operand: "shell", operandChoices: CommandLineContract.shells),
    ])
