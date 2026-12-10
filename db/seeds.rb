User.transaction do
  { manager: [ "Gestor", "admin" ], broker: [ "Corretor", "broker" ] }.each do |role, (default_name, profile)|
    prefix = "SMART_IMOB_#{role.upcase}"
    email = ENV["#{prefix}_EMAIL"]
    password = ENV["#{prefix}_PASSWORD"]
    next if email.blank? && password.blank?

    abort "Informe #{prefix}_EMAIL e #{prefix}_PASSWORD." unless email.present? && password.present?

    user = User.find_or_initialize_by(email: email)
    if user.new_record?
      user.update!(name: ENV.fetch("#{prefix}_NAME", default_name), role: profile, password: password)
    elsif user.role != profile
      abort "O e-mail informado para #{default_name.downcase} já pertence a outro perfil."
    end
    user.update!(team: Team.find_or_create_by!(name: "Maison")) if role == :broker && user.team_id.nil?
  end
end
