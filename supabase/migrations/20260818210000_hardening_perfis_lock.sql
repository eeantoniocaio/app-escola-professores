-- Migration: 20260818210000_hardening_perfis_lock.sql
-- Descrição: Fase 1 do Hardening - Bloqueio Estrito de Autoelevação de Privilégios em public.perfis

-- 1. Redefinir a política RLS de UPDATE para limitar alterações ao próprio ID do usuário
DROP POLICY IF EXISTS "perfis_update_own" ON public.perfis;

CREATE POLICY "perfis_update_own" ON public.perfis
  FOR UPDATE TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- 2. Criar a Trigger BEFORE UPDATE para imutabilidade de id e bloqueio absoluto de papel via REST/SDK
CREATE OR REPLACE FUNCTION public.protect_perfis_immutable_fields()
RETURNS trigger AS $$
DECLARE
  v_admin_override text;
BEGIN
  -- Obter o valor da variável local da sessão da transação atual
  v_admin_override := current_setting('app.admin_override', true);

  -- Bloquear alteração do ID em qualquer situação (imutável)
  IF NEW.id IS DISTINCT FROM OLD.id THEN
    RAISE EXCEPTION 'Ação não permitida: O identificador de perfil (id) é imutável.'
      USING ERRCODE = '42501';
  END IF;

  -- Bloquear alteração do papel via UPDATE direto (REST / SDK)
  IF NEW.papel IS DISTINCT FROM OLD.papel THEN
    -- Permitir alteração SOMENTE se a transação atual for disparada via RPC administrativa autorizada
    IF COALESCE(v_admin_override, 'false') <> 'true' THEN
      RAISE EXCEPTION 'Ação não permitida: O campo papel não pode ser alterado diretamente.'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Vincular a Trigger à tabela public.perfis
DROP TRIGGER IF EXISTS trg_protect_perfis_immutable_fields ON public.perfis;
CREATE TRIGGER trg_protect_perfis_immutable_fields
  BEFORE UPDATE ON public.perfis
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_perfis_immutable_fields();

-- 3. RPC Administrativa Autorizada para Alteração de Papel Exclusivamente por Gestores
CREATE OR REPLACE FUNCTION public.admin_alterar_papel_usuario(
  p_target_user_id uuid,
  p_novo_papel text
)
RETURNS jsonb AS $$
DECLARE
  v_caller_role text;
  v_caller_id uuid;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Usuário não autenticado.';
  END IF;

  -- Verificar se quem está chamando é estritamente o papel Gestão
  v_caller_role := public.get_user_role();
  IF v_caller_role <> 'gestao' THEN
    RAISE EXCEPTION 'Acesso negado: Apenas o papel Gestão pode alterar papéis de usuários.'
      USING ERRCODE = '42501';
  END IF;

  -- Validar o novo papel conforme os papéis permitidos no sistema
  IF p_novo_papel NOT IN ('gestao', 'professor', 'secretaria', 'tecnico', 'agente', 'biblioteca') THEN
    RAISE EXCEPTION 'Papel inválido: %', p_novo_papel;
  END IF;

  -- Ativar override estritamente local (SET LOCAL) para a transação atual
  PERFORM set_config('app.admin_override', 'true', true);

  -- Atualizar o perfil do usuário alvo
  UPDATE public.perfis
  SET papel = p_novo_papel
  WHERE id = p_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Perfil do usuário alvo não foi encontrado.';
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', format('Papel do usuário alterado para %s com sucesso.', p_novo_papel)
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Permissões da RPC Administrativa
REVOKE EXECUTE ON FUNCTION public.admin_alterar_papel_usuario(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_alterar_papel_usuario(uuid, text) TO authenticated;
