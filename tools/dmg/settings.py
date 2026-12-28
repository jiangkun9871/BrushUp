# Window of the disk image, read by dmgbuild
app = defines['app']
format = 'UDZO'
filesystem = 'HFS+'
files = [(app, '刷百遍.app')]
symlinks = {'Applications': '/Applications'}
background = defines['background']
window_rect = ((300, 300), (640, 428))
default_view = 'icon-view'
show_toolbar = show_status_bar = show_tab_view = show_sidebar = show_pathbar = False
arrange_by = None
icon_size = 128
text_size = 13
icon_locations = {'刷百遍.app': (170, 180), 'Applications': (470, 180)}
