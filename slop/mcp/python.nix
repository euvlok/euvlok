{ lib, pythonPrev }:
{
  fastmcp-slim =
    if
      pythonPrev.fastmcp-slim.version == "3.4.7" && lib.strings.versionAtLeast pythonPrev.mcp.version "2"
    then
      pythonPrev.fastmcp-slim.override {
        # FastMCP 3.4.7 needs MCP SDK 1.x, not the newer default
        mcp = pythonPrev.mcp_1;
      }
    else
      pythonPrev.fastmcp-slim;
}
