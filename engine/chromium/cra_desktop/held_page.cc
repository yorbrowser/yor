#include "cra_desktop/held_page.h"

#include <memory>
#include <utility>
#include <vector>

#include "base/functional/bind.h"
#include "base/memory/weak_ptr.h"
#include "base/task/bind_post_task.h"
#include "base/task/sequenced_task_runner.h"
#include "base/time/time.h"
#include "components/viz/common/frame_sinks/copy_output_result.h"
#include "components/viz/common/frame_timing_details.h"
#include "content/public/browser/render_widget_host.h"
#include "content/public/browser/render_widget_host_view.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_user_data.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/aura/window.h"
#include "ui/compositor/compositor.h"
#include "ui/compositor/layer.h"
#include "ui/compositor/layer_delegate.h"
#include "ui/compositor/layer_textured.h"
#include "ui/compositor/paint_recorder.h"
#include "ui/gfx/canvas.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/image/image_skia.h"

namespace cra_desktop {
namespace {

// PageCaptureFreeze's preCaptureTimeout, restoreBarrierTimeout and maxFreezeDuration.
constexpr base::TimeDelta kPicture = base::Seconds(2);
constexpr base::TimeDelta kBack = base::Milliseconds(500);
constexpr base::TimeDelta kLongest = base::Seconds(35);

class HeldPage : public content::WebContentsUserData<HeldPage>, public ui::LayerDelegate {
 public:
  ~HeldPage() override = default;

  void Hold(base::OnceClosure then) {
    ++holds_;
    // One that was on its way out stays.
    ++turn_;
    if (layer_) {
      std::move(then).Run();
      return;
    }
    waiting_.push_back(std::move(then));
    if (waiting_.size() > 1) {
      return;
    }
    content::RenderWidgetHostView* view = Seen();
    if (!view) {
      Go();
      return;
    }
    view->CopyFromSurface(gfx::Rect(), gfx::Size(), kPicture,
                          base::BindPostTaskToCurrentDefault(base::BindOnce(&HeldPage::Pictured, weak_factory_.GetWeakPtr(), view->GetDeviceScaleFactor())));
  }

  void LetGo() {
    if (holds_ == 0 || --holds_ > 0) {
      return;
    }
    const int turn = ++turn_;
    content::RenderWidgetHostView* view = web_contents().GetRenderWidgetHostView();
    if (!layer_ || !view) {
      Drop(turn);
      return;
    }
    view->GetRenderWidgetHost()->InsertVisualStateCallback(base::BindOnce(&HeldPage::Drawn, weak_factory_.GetWeakPtr(), turn));
    DropLater(turn, kBack);
  }

  // ui::LayerDelegate:
  void OnPaintLayer(const ui::PaintContext& context) override {
    ui::PaintRecorder recorder(context, layer_->size());
    recorder.canvas()->DrawImageInt(picture_, 0, 0);
  }
  void OnDeviceScaleFactorChanged(float old_device_scale_factor, float new_device_scale_factor) override {}

 private:
  explicit HeldPage(content::WebContents* contents) : content::WebContentsUserData<HeldPage>(*contents) {}
  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  content::WebContents& web_contents() { return GetWebContents(); }

  // Its view, where a window shows it. One behind other windows counts: what says so can be wrong.
  content::RenderWidgetHostView* Seen() {
    aura::Window* window = web_contents().GetNativeView();
    content::RenderWidgetHostView* view = web_contents().GetRenderWidgetHostView();
    const bool seen = window && window->GetRootWindow() && window->IsVisible() && web_contents().GetVisibility() != content::Visibility::HIDDEN;
    return seen && view && view->IsSurfaceAvailableForCopy() ? view : nullptr;
  }

  void Pictured(float scale, const content::CopyFromSurfaceResult& result) {
    content::RenderWidgetHostView* view = holds_ > 0 ? Seen() : nullptr;
    if (view && result.has_value() && !result->bitmap.drawsNothing()) {
      picture_ = gfx::ImageSkia::CreateFromBitmap(result->bitmap, scale);
      layer_ = std::make_unique<ui::LayerTextured>();
      layer_->SetName("HeldPage");
      layer_->set_delegate(this);
      // The page under it goes on being drawn, or there would be nothing to picture.
      layer_->SetFillsBoundsOpaquely(false);
      layer_->SetBounds(view->GetNativeView()->bounds());
      ui::Layer* page = web_contents().GetNativeView()->layer();
      page->Add(layer_.get());
      page->StackAtTop(layer_.get());
      layer_->SchedulePaint(gfx::Rect(layer_->size()));
      base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(&HeldPage::Overdue, weak_factory_.GetWeakPtr(), ++shown_), kLongest);
    }
    Go();
  }

  void Go() {
    for (base::OnceClosure& each : std::exchange(waiting_, {})) {
      std::move(each).Run();
    }
  }

  // The page's own size is on its way to the screen: it is there with the window's next frame.
  void Drawn(int turn, bool) {
    ui::Compositor* compositor = turn == turn_ && layer_ ? layer_->GetCompositor() : nullptr;
    if (!compositor) {
      Drop(turn);
      return;
    }
    compositor->RequestSuccessfulPresentationTimeForNextFrame(base::BindOnce(
        [](base::WeakPtr<HeldPage> self, int turn, const viz::FrameTimingDetails&) {
          if (self) {
            self->Drop(turn);
          }
        },
        weak_factory_.GetWeakPtr(), turn));
    compositor->ScheduleFullRedraw();
  }

  void DropLater(int turn, base::TimeDelta after) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(&HeldPage::Drop, weak_factory_.GetWeakPtr(), turn), after);
  }
  void Drop(int turn) {
    if (turn == turn_) {
      layer_.reset();
      picture_ = gfx::ImageSkia();
    }
  }
  // A capture that is never answered doesn't leave a dead picture over the page.
  void Overdue(int shown) {
    if (shown == shown_ && layer_) {
      holds_ = 0;
      Drop(++turn_);
    }
  }

  std::unique_ptr<ui::Layer> layer_;
  gfx::ImageSkia picture_;
  std::vector<base::OnceClosure> waiting_;
  int holds_ = 0;
  int turn_ = 0;
  int shown_ = 0;
  base::WeakPtrFactory<HeldPage> weak_factory_{this};
};
WEB_CONTENTS_USER_DATA_KEY_IMPL(HeldPage);

}  // namespace

void HoldPage(content::WebContents* contents, base::OnceClosure then) {
  HeldPage::CreateForWebContents(contents);
  HeldPage::FromWebContents(contents)->Hold(std::move(then));
}

void LetPageGo(content::WebContents* contents) {
  if (HeldPage* held = HeldPage::FromWebContents(contents)) {
    held->LetGo();
  }
}

}  // namespace cra_desktop
