// SPDX-License-Identifier: Apache-2.0

// The catalogue's payloads and schemas are `JSONValue`s, and its style comes
// from DTCG tokens: both live in the module
// `DesignTokens` of Swift-Styles. Re-exporting it lets a client write
// `import DiagramCatalog` alone.
@_exported import DesignTokens
