# Copyright SUSE LLC
# SPDX-License-Identifier: GPL-2.0-or-later

package Dashboard::Controller::Overview;
use Mojo::Base 'Mojolicious::Controller', -signatures;

sub blocked ($self) {
  $self->_render_api_response({blocked => $self->incidents->blocked});
}

sub blocked_new ($self) {
  my $since = $self->param('since');
  $self->notifications->record_check;
  my $blocked      = $self->incidents->blocked;
  my $settings     = $self->notifications->get_settings;
  my $last_checked = $settings->{last_checked};
  if ($since && $last_checked) {
    my $since_ts        = $since / 1000;
    my $last_checked_ts = Mojo::Date->new($last_checked)->epoch // 0;
    if ($last_checked_ts > $since_ts) {
      $self->_render_api_response({blocked => $blocked});
    }
    else {
      $self->_render_api_response({blocked => [], last_checked => $settings->{last_checked}});
    }
  }
  else {
    $self->_render_api_response({blocked => $blocked, last_checked => $settings->{last_checked}});
  }
}

sub list ($self) {
  $self->_render_api_response({incidents => $self->incidents->find});
}

sub incident ($self) {
  my $key = {number => $self->param('incident'), project => $self->param('project'), type => $self->param('type')};

  # Incidents are addressed by the full (number, project, type) key, so an ID-only URL can never match; reject it
  # explicitly instead of letting the NULL comparison below fail as an indistinguishable 404
  my @missing = grep { !(defined $key->{$_} && length $key->{$_}) } qw(project type);
  return $self->render(json => {error => 'Missing ' . join(' and ', @missing)}, status => 400) if @missing;

  my $incidents = $self->incidents;
  my $incident  = $incidents->incident_for($key);
  return $self->render(json => {error => 'Incident not found'}, status => 404) unless $incident;

  $self->_render_api_response(
    {
      details => {
        jobs             => $incidents->openqa_summary_only_aggregates($incident),
        incident         => $incident,
        build_nr         => $incidents->build_nr($incident),
        incident_summary => $incidents->openqa_summary_only_incident($incident)
      }
    }
  );
}

sub repos ($self) {
  $self->_render_api_response({repos => $self->incidents->repos});
}

# HTML!
sub index ($self) {
}

sub _render_api_response ($self, $data) {
  my $updated = $self->jobs->latest_update;
  $data->{last_updated} = defined $updated ? int($updated * 1000) : undef;
  return $self->render(json => $data);
}

1;
