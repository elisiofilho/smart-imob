require "prawn"

class BrokerReportPdf
  NAVY = "17163F"
  ACCENT = "D5A326"
  MUTED = "4D5269"
  SURFACE = "F1F2F8"

  def initialize(broker:, period:, summary:, stages:, metrics:)
    @broker = broker
    @period = period
    @summary = summary
    @stages = stages
    @metrics = metrics
  end

  def render
    @pdf = Prawn::Document.new(page_size: "A4", margin: [ 40, 42, 48, 42 ],
      info: { Title: "Relatório de performance", Author: "Maison Imobiliária" })
    @pdf.fill_color NAVY
    render_summary
    @pdf.number_pages "Maison Imobiliária  |  Smart Imob", at: [ 0, -25 ], size: 9, color: MUTED
    @pdf.render
  end

  private

  def render_summary
    @pdf.image Rails.root.join("app/assets/images/maison-pdf.png").to_s,
      at: [ @pdf.bounds.right - 55, @pdf.cursor ], fit: [ 55, 55 ]
    @pdf.text "MAISON IMOBILIÁRIA", size: 10, style: :bold
    @pdf.move_down 14
    @pdf.text "Relatório de performance", size: 32, style: :bold
    @pdf.move_down 8
    name = @broker.name.encode(Encoding::Windows_1252, undef: :replace, replace: "?").encode(Encoding::UTF_8)
    @pdf.text_box name, at: [ 0, @pdf.cursor ], width: @pdf.bounds.width, height: 24,
      size: 19, overflow: :shrink_to_fit
    @pdf.move_down 25
    @pdf.text "Período: #{date(@period.begin)} a #{date(@period.end)}", size: 11, color: MUTED
    @pdf.move_down 24

    draw_cards([
      [ "Leads recebidos", @metrics.opportunities ],
      [ "Primeiros contatos", count("first_contact") ],
      [ "Vendas realizadas", @stages.fetch("won", 0) ],
      [ "Conversão em vendas", conversion ]
    ])
    @pdf.move_down 8
    @pdf.text "#{@metrics.converted} de #{@metrics.opportunities} leads cadastrados ou atribuídos ao corretor " \
      "no período fecharam venda com ele no mesmo período.", size: 9, color: MUTED

    @pdf.move_down 20
    @pdf.text "Leads por etapa alcançada", size: 17, style: :bold
    @pdf.move_down 9
    stages = Lead::STAGES.map { |stage, label| [ label, @stages.fetch(stage, 0) ] }
    draw_stage_chart(stages, ACCENT)
    @pdf.move_down 5
    @pdf.text "Cada lead conta uma vez por etapa, conforme o responsável na data da movimentação (horário de Maceió).",
      size: 9, color: MUTED
    @pdf.move_down 7
    @pdf.text "Retornos agendados: #{count('follow_up_scheduled')}  |  Retornos concluídos: #{count('follow_up_completed')}",
      size: 10, style: :bold

    @pdf.move_down 20
    draw_shift_summary
  end

  def conversion
    rate = @metrics.conversion_rate
    rate ? "#{format('%.1f', rate).tr('.', ',')}%" : "Sem base"
  end

  def draw_shift_summary
    @pdf.text "Plantão e atendimento", size: 17, style: :bold
    @pdf.move_down 9
    draw_cards([
      [ "Plantões no período", @metrics.shifts_by_mode.values.sum ],
      [ "Horas em plantão", duration(@metrics.shift_seconds_by_mode.values.sum) ],
      [ "Atendimentos iniciados", @metrics.started_services ],
      [ "Atendimentos encerrados", @metrics.finished_services ]
    ])
    @pdf.move_down 10
    @pdf.text "Plantões por modalidade", size: 11, style: :bold
    @pdf.move_down 7
    modes = Shift::MODES.map { |mode, label| [ label, @metrics.shifts_by_mode[mode] ] }
    draw_chart(modes, NAVY)
    @pdf.move_down 5
    @pdf.text "Tempo ativo de atendimento: #{duration(@metrics.active_service_seconds)}  |  " \
      "Plantões em aberto no fim do período: #{@metrics.open_shifts}", size: 10, style: :bold
    @pdf.move_down 7
    @pdf.text "Horas em plantão consideram somente plantões encerrados até o fim do período, com duração limitada às datas selecionadas. " \
      "O tempo ativo soma os atendimentos encerrados no período, descontadas as pausas.", size: 9, color: MUTED, leading: 2
  end

  def duration(seconds)
    hours, minutes = (seconds / 60).divmod(60)
    format("%dh %02dmin", hours, minutes)
  end

  def draw_cards(indicators)
    gap = 8
    width = (@pdf.bounds.width - gap * (indicators.length - 1)) / indicators.length
    top = @pdf.cursor
    indicators.each_with_index do |(label, value), index|
      left = index * (width + gap)
      @pdf.fill_color SURFACE
      @pdf.fill_rectangle [ left, top ], width, 61
      @pdf.fill_color NAVY
      @pdf.text_box value.to_s, at: [ left + 10, top - 9 ], width: width - 20, height: 28, size: 23, style: :bold, overflow: :shrink_to_fit
      @pdf.text_box label, at: [ left + 10, top - 40 ], width: width - 20, height: 13, size: 9, overflow: :shrink_to_fit
    end
    @pdf.move_down 61
  end

  def draw_chart(rows, color)
    max = [ rows.map(&:last).max, 1 ].max
    bar_width = @pdf.bounds.width - 208
    rows.each do |label, value|
      top = @pdf.cursor
      @pdf.text_box label, at: [ 0, top ], width: 159, height: 15, size: 10
      @pdf.fill_color SURFACE
      @pdf.fill_rectangle [ 165, top - 1 ], bar_width, 9
      if value.positive?
        @pdf.fill_color color
        @pdf.fill_rectangle [ 165, top - 1 ], bar_width * value.fdiv(max), 9
      end
      @pdf.fill_color NAVY
      @pdf.text_box value.to_s, at: [ 172 + bar_width, top ], width: 36, height: 15, size: 10, align: :right
      @pdf.move_down 17
    end
  end

  def draw_stage_chart(rows, color)
    gap = 18
    column_width = (@pdf.bounds.width - gap) / 2
    label_width = 94
    count_width = 24
    bar_width = column_width - label_width - count_width - 10
    max = [ rows.map(&:last).max, 1 ].max
    row_count = (rows.length / 2.0).ceil

    rows.each_with_index do |(label, value), index|
      column = index / row_count
      row = index % row_count
      left = column * (column_width + gap)
      top = @pdf.cursor - row * 13
      @pdf.text_box label, at: [ left, top ], width: label_width, height: 12, size: 8, overflow: :shrink_to_fit
      @pdf.fill_color SURFACE
      @pdf.fill_rectangle [ left + label_width + 3, top - 2 ], bar_width, 6
      if value.positive?
        @pdf.fill_color color
        @pdf.fill_rectangle [ left + label_width + 3, top - 2 ], bar_width * value.fdiv(max), 6
      end
      @pdf.fill_color NAVY
      @pdf.text_box value.to_s, at: [ left + label_width + bar_width + 6, top ], width: count_width, height: 12, size: 8, align: :right
    end
    @pdf.move_down(row_count * 13)
  end

  def date(value)
    I18n.l(value, format: :calendar)
  end

  def count(kind)
    @summary.fetch(kind, 0)
  end
end
