import { Controller } from "@hotwired/stimulus";
import { compareSankeyData } from "utils/sankey_comparison";

export default class extends Controller {
  static targets = [
    "display",
    "expandButton",
    "expandedDialog",
  ];
  static values = {
    legacyData: Object,
  };

  connect() {
    this.comparisonResult = null;
    delete this.element.dataset.sankeyComparison;
    this.state = "loading";
  }

  disconnect() {
    this.clear();
  }

  clear() {
    this.comparisonResult = null;
    delete this.element.dataset.sankeyComparison;
    this.expandedDialogTarget.close();
    this.restoreDrag();
  }

  update({ detail }) {
    this.state = detail.state;
    // The legacy chart is by category only, so only that view can be compared.
    this.comparisonResult =
      detail.graph?.basis === "net_by_category"
        ? compareSankeyData(this.legacyDataValue, detail.graph)
        : null;
    this.element.dataset.sankeyComparison = this.comparisonResult || "";
    this.expandButtonTarget.disabled = !detail.ready;
  }

  expand() {
    if (this.state !== "content" || this.expandedDialogTarget.open) return;
    this.section = this.element.closest("[data-sortable-list-target='item']");
    this.originalDraggable = this.section?.getAttribute("draggable");
    this.section?.setAttribute("draggable", "false");
    this.expandedDialogTarget.showModal();
  }

  restoreDrag() {
    if (!this.section) return;
    if (this.originalDraggable === null)
      this.section.removeAttribute("draggable");
    else this.section.setAttribute("draggable", this.originalDraggable);
    this.section = null;
  }

  stopKeydown(event) {
    // The enclosing dashboard section also handles Enter/Space for reordering.
    event.stopPropagation();
  }
}
