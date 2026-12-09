module ApplicationHelper
  def section_link_to(label, path, controllers)
    current = Array(controllers).include?(controller_name)
    link_to label, path, aria: { current: current ? "page" : nil }
  end
end
