#!/usr/bin/env node
/**
 * NodeForge Studio v8.0 — Zero-Dependency MCP Server (stdio JSON-RPC 2.0)
 * Gives AI agents full programmatic access to Godot 4 NodeForge:
 *   - Logic Graphs (Designer actions for GDScript, ClassDB Pro nodes, Pro AI & 6-State FSM Toolkit, Typed Functions & Reusable SubGraphs, Live Visual Debugger + Breakpoints, class_name, GDScript/C#/C++)
 *   - Custom Resources (extends Resource + .tres asset creation & wiring)
 *   - Shader Studio (130 nodes, ALL 5 Godot shader types: spatial, canvas_item, post_fx, sky, particles)
 *   - Particle VFX Studio (10 presets -> native GPUParticles3D .tscn)
 *   - Scene Wiring & Quick-Setup + Real 1:1 Vulkan GPU Preview Rendering!
 */

import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_PROJECT = process.env.NODEFORGE_PROJECT || path.resolve(__dirname, "..");

function findGodotBinary() {
  if (process.env.GODOT_BIN && fs.existsSync(process.env.GODOT_BIN)) {
    return process.env.GODOT_BIN;
  }
  const candidates = process.platform === "win32"
    ? [
        "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Godot Engine\\godot.windows.opt.tools.64.exe",
        "C:\\Program Files\\Godot\\godot.windows.opt.tools.64.exe",
        "godot.exe",
        "godot",
      ]
    : ["/Applications/Godot.app/Contents/MacOS/Godot", "/usr/bin/godot", "/usr/local/bin/godot", "godot"];
  for (const c of candidates) {
    if (c.includes(path.sep) || c.includes("/")) {
      if (fs.existsSync(c)) return c;
    } else {
      return c;
    }
  }
  return "godot";
}

function runGodotCli(projectPath, action, params, gpuRender = false) {
  return new Promise((resolve) => {
    const godotBin = findGodotBinary();
    const proj = path.resolve(projectPath || DEFAULT_PROJECT);
    const cliScript = path.join(proj, "addons", "nodeforge", "cli", "nodeforge_cli.gd");
    if (!fs.existsSync(cliScript)) {
      resolve({
        ok: false,
        error: `NodeForge CLI bridge not found at ${cliScript}. Install addons/nodeforge into this Godot project first.`,
      });
      return;
    }

    const tmpDir = path.join(os.tmpdir(), "nodeforge_mcp");
    fs.mkdirSync(tmpDir, { recursive: true });
    const id = crypto.randomBytes(6).toString("hex");
    const reqPath = path.join(tmpDir, `req_${id}.json`);
    const respPath = path.join(tmpDir, `resp_${id}.json`);
    fs.writeFileSync(reqPath, JSON.stringify({ action, params }, null, 2), "utf8");

    const args = gpuRender
      ? ["--audio-driver", "Dummy", "--resolution", `${params.width || 640}x${params.height || 640}`, "--path", proj, "--script", "res://addons/nodeforge/cli/nodeforge_cli.gd", "--", reqPath, respPath]
      : ["--headless", "--audio-driver", "Dummy", "--path", proj, "--script", "res://addons/nodeforge/cli/nodeforge_cli.gd", "--", reqPath, respPath];

    let stdout = "";
    let stderr = "";
    let outLog = "";
    let errLog = "";
    let child;
    if (gpuRender && process.platform === "win32") {
      outLog = path.join(tmpDir, `out_${id}.log`);
      errLog = path.join(tmpDir, `err_${id}.log`);
      const esc = (s) => `'${String(s).replace(/'/g, "''")}'`;
      const argList = args.map(esc).join(",");
      const psCmd = `$p = Start-Process -FilePath ${esc(godotBin)} -ArgumentList @(${argList}) -WindowStyle Minimized -Wait -PassThru -RedirectStandardOutput ${esc(outLog)} -RedirectStandardError ${esc(errLog)}; exit $p.ExitCode`;
      child = spawn("powershell.exe", ["-NoProfile", "-Command", psCmd], { windowsHide: true });
    } else {
      child = spawn(godotBin, args, { windowsHide: true });
      child.stdout.on("data", (d) => { stdout += d.toString(); });
      child.stderr.on("data", (d) => { stderr += d.toString(); });
    }
    const cleanupLogs = () => {
      if (outLog && fs.existsSync(outLog)) { stdout = fs.readFileSync(outLog, "utf8"); try { fs.unlinkSync(outLog); } catch {} }
      if (errLog && fs.existsSync(errLog)) { stderr = fs.readFileSync(errLog, "utf8"); try { fs.unlinkSync(errLog); } catch {} }
    };
    const timer = setTimeout(() => {
      try {
        if (process.platform === "win32" && child.pid) {
          spawn("taskkill", ["/T", "/F", "/PID", String(child.pid)], { windowsHide: true });
        } else {
          child.kill();
        }
      } catch {}
    }, gpuRender ? 60000 : 30000);

    child.on("error", (err) => {
      clearTimeout(timer);
      cleanupLogs();
      try { fs.unlinkSync(reqPath); } catch {}
      resolve({ ok: false, error: `Failed to launch Godot (${godotBin}): ${err.message}` });
    });
    child.on("close", (code) => {
      clearTimeout(timer);
      cleanupLogs();
      let payload = null;
      if (fs.existsSync(respPath)) {
        try { payload = JSON.parse(fs.readFileSync(respPath, "utf8")); } catch {}
        try { fs.unlinkSync(respPath); } catch {}
      }
      try { fs.unlinkSync(reqPath); } catch {}
      if (!payload) {
        resolve({ ok: false, exit_code: code, error: "Godot CLI returned no response JSON", stdout: stdout.slice(-2000), stderr: stderr.slice(-2000) });
      } else {
        if (stderr.trim()) payload.godot_stderr = stderr.trim().slice(-2000);
        resolve(payload);
      }
    });
  });
}

const PROJ_PROP = {
  project_path: { type: "string", description: "Absolute path to the Godot 4 project directory (defaults to NODEFORGE_PROJECT)." },
};

const TOOLS = [
  {
    name: "nodeforge_discover",
    description: "Discover all NodeForge Logic Graphs (*.nfg.json), Shaders (*.nfs.json), VFX (*.nfv.json), Resources (*.tres), Scenes (*.tscn), and available templates/presets in a Godot 4 project.",
    inputSchema: { type: "object", properties: { ...PROJ_PROP } },
  },
  {
    name: "nodeforge_catalog",
    description: "Query exact live NodeForge node definitions (Logic nodes including Designer actions for GDScript, Pro AI & 6-State FSM Toolkit + Functions & SubGraphs + ClassDB Pro methods, 130 Shader nodes across all 5 modes, 10 VFX presets) including exact pin names, types, defaults, and properties.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        domain: { type: "string", enum: ["logic", "shader", "vfx"], description: "Catalog domain to query." },
        search: { type: "string", description: "Optional keyword filter (e.g. 'raycast', 'resource', 'sky', 'particles', 'brick')." },
        category: { type: "string", description: "Optional category filter (e.g. 'Resources', 'Lists & Maps', 'Sky & Particles')." },
        base_class: { type: "string", description: "Godot base class for Pro ClassDB discovery (default 'Node3D')." },
        include_pro: { type: "boolean", description: "Include live Godot ClassDB Pro nodes in addition to manual nodes." },
        limit: { type: "integer", description: "Max nodes to return (default 80, max 500)." },
      },
      required: ["domain"],
    },
  },
  {
    name: "nodeforge_logic_inspect",
    description: "Read an existing Logic Graph (*.nfg.json) with all variables, nodes, connections, class_name, base_class, and live Validator lint issues.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        graph_path: { type: "string", description: "Godot resource path to graph (e.g. 'res://graphs/player_controller.nfg.json')." },
      },
      required: ["graph_path"],
    },
  },
  {
    name: "nodeforge_logic_create",
    description: "Create a Logic Graph (*.nfg.json) from a starter template or custom spec (supports Typed Functions & reusable external SubGraphs, Live Debug & Breakpoints, Topological Auto-Layout, class_name, custom base_class/Resource, variables with Resource subtypes, nodes with symbolic 'ref' IDs, connections, auto-fix), and compile to GDScript / C# / C++.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        graph_name: { type: "string", description: "Graph name (PascalCase or snake_case)." },
        template_id: { type: "string", description: "Optional starter template ID (24 available; see nodeforge_discover)." },
        class_name: { type: "string", description: "Optional global Godot class_name / C# [GlobalClass]." },
        base_class: { type: "string", description: "Godot parent class or custom class_name (e.g. 'CharacterBody3D', 'Resource', 'Node3D')." },
        target_language: { type: "string", enum: ["gdscript", "csharp", "cpp"] },
        graph_path: { type: "string", description: "Optional custom res://graphs/...nfg.json path." },
        output_path: { type: "string", description: "Optional custom compiled script path." },
        functions: { type: "array", items: { type: "object" }, description: "Array of typed functions {name, return_type?, a_type?, b_type?, c_type?}." },
        variables: { type: "array", items: { type: "object" }, description: "Array of {name, type, default, exported, subtype}." },
        nodes: { type: "array", items: { type: "object" }, description: "Array of {ref?, type, pos?, props?, inputs?}." },
        connections: { type: "array", items: { type: "object" }, description: "Array of {from_node, from_port, to_node, to_port, is_exec?} (node IDs or refs)." },
        groups: { type: "array", items: { type: "object" } },
        debug_trace: { type: "boolean", description: "Emit Live Visual Debugger telemetry (EngineDebugger.send_message) in debug builds." },
        breakpoints: { type: "array", description: "Node IDs or symbolic refs to mark as Breakpoints." },
        auto_layout: { type: "boolean", description: "Run topological Auto-Layout before saving." },
        auto_fix: { type: "boolean", description: "Run Validator auto-fix before compiling (default true)." },
      },
      required: ["graph_name"],
    },
  },
  {
    name: "nodeforge_logic_edit",
    description: "Non-destructively edit an existing Logic Graph (*.nfg.json): change class_name/base_class/language, add/remove/rename variables & functions, toggle Live Debug & Breakpoints, run Auto-Layout, add/remove/update nodes & connections, validate, and recompile.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        graph_path: { type: "string", description: "Path to existing *.nfg.json." },
        class_name: { type: "string" },
        base_class: { type: "string" },
        target_language: { type: "string", enum: ["gdscript", "csharp", "cpp"] },
        functions: { type: "array", items: { type: "object" } },
        remove_functions: { type: "array", items: { type: "string" } },
        rename_function: { type: "object", description: "{old: string, new: string} — refactor function name across all fn/define, fn/call, fn/call_pure nodes." },
        variables: { type: "array", items: { type: "object" } },
        remove_variables: { type: "array", items: { type: "string" } },
        rename_variable: { type: "object", description: "{old: string, new: string} — refactor variable name across all var/get & var/set nodes." },
        nodes: { type: "array", items: { type: "object" } },
        update_nodes: { type: "array", items: { type: "object" } },
        remove_nodes: { type: "array", items: { type: "integer" } },
        connections: { type: "array", items: { type: "object" } },
        remove_connections: { type: "array", items: { type: "object" } },
        groups: { type: "array", items: { type: "object" } },
        debug_trace: { type: "boolean" },
        breakpoints: { type: "array" },
        auto_layout: { type: "boolean" },
        auto_fix: { type: "boolean" },
      },
      required: ["graph_path"],
    },
  },
  {
    name: "nodeforge_logic_compile",
    description: "Compile and strictly parse-verify one Logic Graph (*.nfg.json) or ALL project graphs (when graph_path is omitted).",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        graph_path: { type: "string", description: "Optional res:// path; omit to compile all project graphs." },
        language: { type: "string", enum: ["gdscript", "csharp", "cpp"] },
      },
    },
  },
  {
    name: "nodeforge_resource_create",
    description: "Create a typed Godot 4 Custom Resource class (class_name + extends Resource) and/or mint a reusable .tres data asset file with field values (e.g. WeaponData -> plasma_rifle.tres).",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        script_path: { type: "string", description: "Existing Resource script path (res://scripts/weapon_data.gd). Omit to create a new Resource class graph." },
        resource_name: { type: "string", description: "Name for new Resource graph if script_path is omitted." },
        class_name: { type: "string", description: "Global class_name (e.g. 'WeaponData')." },
        base_class: { type: "string", description: "Parent Resource class (default 'Resource')." },
        fields: { type: "array", items: { type: "object" }, description: "Exported fields for new Resource class: [{name, type, default, subtype?}]." },
        tres_path: { type: "string", description: "Optional .tres path to mint (e.g. 'res://resources/plasma_rifle.tres')." },
        values: { type: "object", description: "Field values to store inside the minted .tres asset (res:// strings auto-load as Resources!)." },
      },
    },
  },
  {
    name: "nodeforge_shader_create",
    description: "Create a Shader Studio graph (*.nfs.json) across ALL 5 Godot 4 shader types (spatial, canvas_item, post_fx, sky, particles) from a preset or custom nodes, compile .gdshader, and optionally export a .tres ShaderMaterial.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        shader_name: { type: "string" },
        preset_id: { type: "string", description: "Optional starter preset ID (34 available; see nodeforge_discover)." },
        shader_type: { type: "string", enum: ["spatial", "canvas_item", "post_fx", "sky", "particles"] },
        render_mode: { type: "string", enum: ["opaque", "transparent", "additive", "unshaded", "transparent_unshaded"] },
        cull_mode: { type: "string", enum: ["back", "disabled"] },
        uniforms: { type: "array", items: { type: "object" } },
        nodes: { type: "array", items: { type: "object" } },
        connections: { type: "array", items: { type: "object" } },
        export_tres: { type: "boolean", description: "Also save a ready-to-use .tres ShaderMaterial (default true)." },
      },
      required: ["shader_name"],
    },
  },
  {
    name: "nodeforge_vfx_create",
    description: "Create a Particle VFX Studio asset (*.nfv.json) from a preset + custom overrides and export a native GPUParticles3D .tscn prefab.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        vfx_name: { type: "string" },
        preset_id: { type: "string", description: "Preset ID (energy_explosion, portal_sparks, campfire_embers, level_up_ring, loot_pop, hit_sparks, mystic_aura, toxic_bubbles, snow_ash, dash_trail)." },
        overrides: { type: "object", description: "Optional parameter overrides (amount, lifetime, one_shot, particle_shape, color_start, vortex_swirl, etc.)." },
        output_path: { type: "string" },
      },
      required: ["vfx_name"],
    },
  },
  {
    name: "nodeforge_scene_wire",
    description: "Safely wire NodeForge outputs into any .tscn scene using Godot's PackedScene API: attach scripts + exported .tres/PackedScene properties, apply materials/skies/particle shaders, instance VFX/scene prefabs, or run Quick-Setup tools.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        wire_action: { type: "string", enum: ["attach_script", "apply_material", "instance_scene", "quick_setup"] },
        scene_path: { type: "string", description: "Target .tscn path (not required for quick_setup input_map)." },
        node_path: { type: "string", description: "Target node path inside scene ('.' for root)." },
        script_path: { type: "string" },
        properties: { type: "object", description: "Properties to set after attaching script (res:// paths auto-load as Resources!)." },
        material_path: { type: "string", description: ".tres Material or .gdshader path." },
        prefab_path: { type: "string", description: ".tscn prefab path for instance_scene." },
        instance_name: { type: "string" },
        position: { type: "array", items: { type: "number" } },
        tool_id: { type: "string", enum: ["cinematic_sky", "input_map", "navmesh_floor", "player_camera_rig", "shader_gallery"] },
      },
      required: ["wire_action"],
    },
  },
  {
    name: "nodeforge_render_preview",
    description: "Render a real 1:1 Vulkan GPU preview PNG of any NodeForge shader (.nfs.json / .gdshader across all 5 modes) or VFX (.nfv.json / .tscn) in muted minimized Godot so an AI agent can visually verify its own output.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJ_PROP,
        asset_path: { type: "string", description: "res:// path to .nfs.json, .gdshader, .nfv.json, or .tscn." },
        out_png: { type: "string", description: "Absolute output PNG path." },
        width: { type: "integer", description: "Render width (default 640)." },
        height: { type: "integer", description: "Render height (default 640)." },
      },
      required: ["asset_path"],
    },
  },
];

const ACTION_MAP = {
  nodeforge_discover: { action: "discover", gpu: false },
  nodeforge_catalog: { action: "catalog", gpu: false },
  nodeforge_logic_inspect: { action: "logic_inspect", gpu: false },
  nodeforge_logic_create: { action: "logic_create", gpu: false },
  nodeforge_logic_edit: { action: "logic_edit", gpu: false },
  nodeforge_logic_compile: { action: "logic_compile", gpu: false },
  nodeforge_resource_create: { action: "resource_create", gpu: false },
  nodeforge_shader_create: { action: "shader_create", gpu: false },
  nodeforge_vfx_create: { action: "vfx_create", gpu: false },
  nodeforge_scene_wire: { action: "scene_wire", gpu: false },
  nodeforge_render_preview: { action: "render_preview", gpu: true },
};

let useContentLength = false;

function sendMessage(msg) {
  const json = JSON.stringify(msg);
  if (useContentLength) {
    process.stdout.write(`Content-Length: ${Buffer.byteLength(json, "utf8")}\r\n\r\n${json}`);
  } else {
    process.stdout.write(json + "\n");
  }
}

async function handleRequest(msg) {
  const { id, method, params } = msg;
  if (method === "notifications/initialized" || method === "notifications/cancelled") {
    return;
  }
  if (method === "initialize") {
    sendMessage({
      jsonrpc: "2.0",
      id,
      result: {
        protocolVersion: params?.protocolVersion || "2024-11-05",
        capabilities: { tools: {} },
        serverInfo: { name: "godot-nodeforge-mcp", version: "8.0.0" },
      },
    });
    return;
  }
  if (method === "ping") {
    sendMessage({ jsonrpc: "2.0", id, result: {} });
    return;
  }
  if (method === "tools/list") {
    sendMessage({ jsonrpc: "2.0", id, result: { tools: TOOLS } });
    return;
  }
  if (method === "tools/call") {
    const toolName = params?.name;
    const args = params?.arguments || {};
    const entry = ACTION_MAP[toolName];
    if (!entry) {
      sendMessage({ jsonrpc: "2.0", id, error: { code: -32601, message: `Unknown tool: ${toolName}` } });
      return;
    }
    const proj = args.project_path || DEFAULT_PROJECT;
    const result = await runGodotCli(proj, entry.action, args, entry.gpu);
    sendMessage({
      jsonrpc: "2.0",
      id,
      result: {
        content: [{ type: "text", text: JSON.stringify(result, null, 2) }],
        isError: !result.ok,
      },
    });
    return;
  }
  if (id !== undefined) {
    sendMessage({ jsonrpc: "2.0", id, error: { code: -32601, message: `Method not found: ${method}` } });
  }
}

// Dual stdio framing parser (handles both NDJSON and Content-Length headers cleanly)
let buf = Buffer.alloc(0);
process.stdin.on("data", (chunk) => {
  buf = Buffer.concat([buf, chunk]);
  while (buf.length > 0) {
    const str = buf.toString("utf8");
    if (/^\s*content-length\s*:/i.test(str)) {
      useContentLength = true;
      const hdrEnd = buf.indexOf("\r\n\r\n");
      if (hdrEnd === -1) break;
      const header = buf.slice(0, hdrEnd).toString("utf8");
      const m = /content-length\s*:\s*(\d+)/i.exec(header);
      if (!m) { buf = Buffer.alloc(0); break; }
      const len = parseInt(m[1], 10);
      const bodyStart = hdrEnd + 4;
      if (buf.length < bodyStart + len) break;
      const body = buf.slice(bodyStart, bodyStart + len).toString("utf8");
      buf = buf.slice(bodyStart + len);
      try {
        handleRequest(JSON.parse(body));
      } catch (e) {
        sendMessage({ jsonrpc: "2.0", id: null, error: { code: -32700, message: `Parse error: ${e.message}` } });
      }
    } else {
      const nl = buf.indexOf("\n");
      if (nl === -1) break;
      const line = buf.slice(0, nl).toString("utf8").trim();
      buf = buf.slice(nl + 1);
      if (!line) continue;
      try {
        handleRequest(JSON.parse(line));
      } catch (e) {
        sendMessage({ jsonrpc: "2.0", id: null, error: { code: -32700, message: `Parse error: ${e.message}` } });
      }
    }
  }
});
