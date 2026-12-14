import { Component, type ReactNode } from "react";

interface Props {
  children: ReactNode;
  /** releases the NUI focus and closes the panel */
  onClose: () => void;
}

/** A render error of a panel (a bad schema) stays inside the panel: without it React unmounts the whole core UI
 *  (notifications, progress bars, every later panel) until tgiann-lib restarts. Shows the error and gives the
 *  focus back; the next open mounts a fresh panel. */
export default class PanelErrorBoundary extends Component<Props, { error: Error | null }> {
  state = { error: null as Error | null };

  static getDerivedStateFromError(error: Error) {
    return { error };
  }

  componentDidCatch(error: Error) {
    console.error("[tgiann-lib admin panel]", error);
  }

  render() {
    if (!this.state.error) return this.props.children;
    return (
      <div className="tgi-admin fixed inset-0 flex items-center justify-center">
        <div className="flex max-w-[60vh] flex-col gap-[1.2vh] rounded-[1vh] border border-[#FFFFFF14] bg-[#141414] p-[2vh] text-white">
          <span className="text-[1.6vh] font-semibold">Admin panel error</span>
          <code className="whitespace-pre-wrap break-words text-[1.2vh] text-[#F87171]">{this.state.error.message}</code>
          <button type="button" className="h-[3.2vh] rounded-[0.4vh] bg-[#FFFFFF0F] px-[1.2vh] text-center text-[1.2vh] hover:bg-[#FFFFFF1F]" onClick={this.props.onClose}>
            Close
          </button>
        </div>
      </div>
    );
  }
}
