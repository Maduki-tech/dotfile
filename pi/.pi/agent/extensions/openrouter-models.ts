import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { DynamicBorder } from "@earendil-works/pi-coding-agent";
import {
  Container,
  Input,
  Key,
  SelectList,
  Text,
  matchesKey,
  type SelectItem,
  visibleWidth,
} from "@earendil-works/pi-tui";

const MODELS_URL = "https://openrouter.ai/api/v1/models";

type OpenRouterModel = {
  id: string;
  name?: string;
  pricing?: {
    prompt?: string;
    completion?: string;
  };
};

function pricePerMillion(value: string | undefined): number {
  const price = Number(value ?? 0);
  return Number.isFinite(price) ? price * 1_000_000 : 0;
}

function formatPrice(value: string | undefined): string {
  const price = pricePerMillion(value);
  if (price === 0) return "free";
  if (price < 0.01) return `$${price.toFixed(4)}`;
  if (price < 1) return `$${price.toFixed(3)}`;
  return `$${price.toFixed(2)}`;
}

function matchesSearch(model: OpenRouterModel, query: string): boolean {
  const search = query.trim().toLowerCase();
  if (!search) return true;
  return model.id.toLowerCase().includes(search) || model.name?.toLowerCase().includes(search) === true;
}

async function fetchModels(): Promise<OpenRouterModel[]> {
  const response = await fetch(MODELS_URL, {
    headers: { Accept: "application/json" },
  });
  if (!response.ok) throw new Error(`OpenRouter returned HTTP ${response.status}`);

  const payload = (await response.json()) as { data?: OpenRouterModel[] };
  return (payload.data ?? [])
    .filter((model) => typeof model.id === "string")
    .sort((a, b) => a.id.localeCompare(b.id));
}

export default function (pi: ExtensionAPI) {
  pi.registerCommand("or-model", {
    description: "Search OpenRouter models by name and price",
    handler: async (args, ctx) => {
      if (!ctx.hasUI) return;

      const query = args.trim();

      let liveModels: OpenRouterModel[];
      try {
        liveModels = await fetchModels();
      } catch (error) {
        ctx.ui.notify(`Could not load OpenRouter models: ${String(error)}`, "error");
        return;
      }

      const piModels = new Map(
        liveModels
          .map((model) => [model.id, ctx.modelRegistry.find("openrouter", model.id)] as const)
          .filter((entry): entry is [string, NonNullable<(typeof entry)[1]>] => entry[1] !== undefined),
      );
      const matches = liveModels.filter((model) => piModels.has(model.id));

      if (matches.length === 0) {
        ctx.ui.notify("No selectable OpenRouter models are registered in Pi", "warning");
        return;
      }

      const byId = new Map(matches.map((model) => [model.id, model]));
      const priceText = (model: OpenRouterModel) =>
        `input ${formatPrice(model.pricing?.prompt)} / output ${formatPrice(model.pricing?.completion)}`;
      const priceWidth = Math.max(...matches.map((model) => visibleWidth(priceText(model))));
      const makeItems = (search: string): SelectItem[] =>
        matches
          .filter((model) => matchesSearch(model, search))
          .map((model) => ({
            value: model.id,
            label: model.id,
            description: priceText(model).padStart(priceWidth),
          }));

      const selectedId = await ctx.ui.custom<string | null>((tui, theme, _keybindings, done) => {
        const container = new Container();
        const listHolder = new Container();
        const search = new Input({ prompt: "Search: ", placeholder: "type a model name or provider" });
        search.focused = true;
        let list: SelectList;
        let listWidth = 0;
        let selectedValue: string | undefined;

        const createList = (filter: string, width: number) => {
          const items = makeItems(filter);
          const primaryWidth = width > 0 ? Math.max(20, width - priceWidth - 4) : 40;
          list = new SelectList(items, 12, {
            selectedPrefix: (text) => theme.fg("accent", text),
            selectedText: (text) => theme.fg("accent", text),
            description: (text) => theme.fg("muted", text),
            scrollInfo: (text) => theme.fg("dim", text),
            noMatch: (text) => theme.fg("warning", text),
          }, {
            minPrimaryColumnWidth: primaryWidth,
            maxPrimaryColumnWidth: primaryWidth,
          });
          const selectedIndex = items.findIndex((item) => item.value === selectedValue);
          if (selectedIndex >= 0) list.setSelectedIndex(selectedIndex);
          list.onSelect = (item) => done(item.value);
          list.onSelectionChange = (item) => { selectedValue = item.value; };
          list.onCancel = () => done(null);
          listHolder.addChild(list);
        };

        search.setValue(query);
        createList(query, 0);
        container.addChild(new DynamicBorder((text: string) => theme.fg("accent", text)));
        container.addChild(new Text(theme.fg("accent", theme.bold("OpenRouter models"))));
        container.addChild(search);
        container.addChild(listHolder);
        container.addChild(new Text(theme.fg("dim", "type to filter · ↑↓ navigate · enter select · esc/ctrl+c cancel")));
        container.addChild(new DynamicBorder((text: string) => theme.fg("accent", text)));

        const replaceList = () => {
          selectedValue = undefined;
          listHolder.removeChild(list);
          createList(search.getValue(), listWidth);
        };

        return {
          render: (width: number) => {
            if (width !== listWidth) {
              selectedValue = list.getSelectedItem()?.value ?? selectedValue;
              listHolder.removeChild(list);
              listWidth = width;
              createList(search.getValue(), width);
            }
            return container.render(width);
          },
          invalidate: () => container.invalidate(),
          handleInput: (data: string) => {
            if (matchesKey(data, Key.up) || matchesKey(data, Key.down) || matchesKey(data, Key.enter)) {
              list.handleInput(data);
            } else if (matchesKey(data, Key.escape) || matchesKey(data, Key.ctrl("c"))) {
              done(null);
            } else {
              const before = search.getValue();
              search.handleInput(data);
              if (search.getValue() !== before) replaceList();
            }
            tui.requestRender();
          },
        };
      });

      if (!selectedId) return;
      const model = piModels.get(selectedId);
      const live = byId.get(selectedId);
      if (!model || !live) return;

      if (!(await pi.setModel(model))) {
        ctx.ui.notify("OpenRouter authentication is not configured", "error");
        return;
      }

      ctx.ui.notify(
        `Selected ${selectedId} · input ${formatPrice(live.pricing?.prompt)} / output ${formatPrice(live.pricing?.completion)} per 1M tokens`,
        "info",
      );
    },
  });
}
