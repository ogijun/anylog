# 本の記録。films / dishes / places / videos とほぼ同じ形をしているが、意図的に統合しない。
# 1つのフォームに「今どの種類か」という状態を持たせないための重複。
class BooksController < ApplicationController
  before_action { @causes = Timeline.recent(limit: 50) }

  def new
    # /capture から subject パラメータ付きで来たら値を埋める。保存はしない。
    @subject = Subject.new(params.key?(:subject) ? subject_params : { kind: "book" })
    flash.now[:notice] = "書名と著者を openBD から入れた。" if fill_from_isbn(@subject)
    @event = Event.new(type: "wished", occurred_on: "今日", source_url: params[:source_url])
    @image_url = params.dig(:subject, :image_url)
  end

  def create
    @event = Recorder.start(subject: subject_params, event: event_params)
    redirect_to @event.subject, notice: attach_captured_cover(@event.subject)
  rescue ActiveRecord::RecordInvalid
    @image_url = params.dig(:subject, :image_url)
    @subject = Subject.new(subject_params)
    @event = Event.new(event_params)
    @subject.validate
    @event.validate
    render :new, status: :unprocessable_entity
  end

  private

  # ISBN だけ分かっていて書名が無いとき (Amazon の短縮 URL から来たときなど)、書名と著者を引いて埋める。
  # 分かっている値は上書きしない。保存はしない。埋めたら true。
  def fill_from_isbn(subject)
    return false if subject.title.present? || subject.external_ids["isbn"].blank?

    found = BookInfo.lookup(subject.external_ids["isbn"]) or return false
    subject.title = found.title
    subject.creator = subject.creator.presence || found.creator
    true
  end

  def subject_params
    p = params.expect(subject: [ :title, :creator, :isbn, :url, :cover ])
    { kind: "book", title: p[:title], creator: p[:creator], cover: p[:cover],
      external_ids: { "isbn" => p[:isbn], "url" => p[:url] }.compact_blank }
  end

  def event_params
    p = params.expect(event: [ :type, :occurred_on, :rating, :note, :caused_by, :source_url ])
    { type: p[:type], rating: p[:rating], note: p[:note], caused_by: p[:caused_by], source_url: p[:source_url],
      occurred_on: FuzzyTimestamp.parse(p[:occurred_on], now: Time.current) }
  end
end
