require "csv"

class BrokerReportsController < ApplicationController
  PAGE_SIZE = 50

  before_action :require_manager
  before_action :load_report, except: :index

  def index
    @brokers = User.where(role: %i[ broker sdr ]).order(:name, :id)
    @brokers = @brokers.where(team_id: current_user.managed_team&.id || -1) if current_user.manager?
  end

  def show
    load_totals
    @page = params[:page].to_s.to_i.clamp(1, [ (@summary.values.sum.to_f / PAGE_SIZE).ceil, 1 ].max)
    @movements = ordered_events.offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
    @has_next_page = @movements.length > PAGE_SIZE
    @movements.pop if @has_next_page
  end

  def download
    data = CSV.generate(+"\uFEFF", col_sep: ";", force_quotes: true) do |csv|
      csv << [ "Corretor", "Lead", "Movimentação", "Detalhes", "Autor", "Ocorreu em", "Lançado em" ]
      ordered_events.reorder(nil).find_each(cursor: %i[ occurred_at id ], order: %i[ desc desc ]) do |event|
        csv << [
          @broker.name, event.lead.name, LeadEvent::LABELS.fetch(event.kind),
          helpers.lead_event_details(event), event.actor.name,
          I18n.l(event.occurred_at, format: :operational), I18n.l(event.created_at, format: :operational)
        ].map { |value| spreadsheet_text(value) }
      end
    end
    send_data data, filename: "relatorio-corretor-#{@broker.id}-#{@start_on}-#{@end_on}.csv",
      type: "text/csv; charset=utf-8"
  end

  def pdf
    load_totals
    period = @start_on..@end_on
    metrics = BrokerReportMetrics.new(broker: @broker, period: period, events: @events)
    data = BrokerReportPdf.new(broker: @broker, period: period, summary: @summary,
      stages: @stages, metrics: metrics).render
    response.headers["Cache-Control"] = "private, no-store"
    send_data data, filename: "relatorio-de-performance-#{@broker.id}-#{@start_on}-#{@end_on}.pdf", type: "application/pdf"
  end

  private

  def load_totals
    @summary = @events.group(:kind).count
    aliases = Lead::STAGE_ALIASES.map do |legacy, canonical|
      "WHEN '#{legacy}' THEN '#{canonical}'"
    end.join(" ")
    stage = Arel.sql(<<~SQL.squish)
      CASE WHEN kind = 'registered' THEN 'attempted_contact'
      ELSE CASE details->>'to' #{aliases} ELSE details->>'to' END END
    SQL
    @stages = @events.where(kind: %w[ registered stage_changed ]).group(stage).distinct.count(:lead_id)
  end

  def load_report
    @broker = User.where(role: %i[ broker sdr ]).find(params[:broker_id])
    raise ActiveRecord::RecordNotFound if current_user.manager? && @broker.team_id != current_user.managed_team&.id
    @start_on = report_date(:start_on, Date.current.beginning_of_month)
    @end_on = report_date(:end_on, Date.current)

    unless @start_on && @end_on && @start_on <= @end_on
      redirect_to broker_report_path(@broker), alert: "Informe um período válido.", status: :see_other
      return
    end

    @filters = { start_on: @start_on.iso8601, end_on: @end_on.iso8601 }
    @events = LeadEvent.where(assignee: @broker, occurred_at: @start_on.beginning_of_day...(@end_on + 1).beginning_of_day)
  end

  def report_date(key, default)
    return default if params[key].nil?

    input = params[key].to_s
    Date.iso8601(input) if input.match?(/\A[1-9]\d{3}-\d{2}-\d{2}\z/)
  rescue Date::Error
    nil
  end

  def ordered_events
    @events.includes(:lead, :actor).order(occurred_at: :desc, id: :desc)
  end

  def spreadsheet_text(value)
    value.to_s.match?(/\A(?:[[:space:]]*[=+\-@]|[\t\r\n])/) ? "'#{value}" : value
  end
end
